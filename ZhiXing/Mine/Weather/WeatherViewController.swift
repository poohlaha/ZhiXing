//
//  WeatherViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import CoreLocation
import MapKit
import UIKit

/// 沉浸式天气详情页面（iPhone 天气同款视觉）
/// - 全屏动态天空与雨/雪/云/星动画背景
/// - 顶部居中大温度 + 滚动吸顶简版标题
/// - 毛玻璃卡片：AQI 彩虹条、24 小时预报、7 天温差条（含今日当前温度白点）、2×2 环境指标、穿衣建议
/// - 底部悬浮毛玻璃栏：返回、多城市分页胶囊、城市管理
/// - 全面适配浅色与深色模式
final class WeatherViewController: UIViewController {
    private enum HourlyDisplayMode: Int, CaseIterable {
        case temperature = 0
        case precipitation = 1
        case wind = 2

        var subtitle: String {
            switch self {
            case .temperature: return "气温 (°C)"
            case .precipitation: return "降水概率 (%)"
            case .wind: return "风速 (km/h)"
            }
        }

        var symbolName: String {
            switch self {
            case .temperature: return "cloud.fill"
            case .precipitation: return "drop.fill"
            case .wind: return "wind"
            }
        }
    }

    private let previewCity: WeatherCity?
    var onAddPreviewCity: ((WeatherCity) -> Void)?
    private var isPreviewMode: Bool { previewCity != nil }

    private var currentCity: WeatherCity? = WeatherDataStore.shared.activeCity()
    private var currentSnapshot: WeatherSnapshot?
    private var hasAttemptedAutoLocation = false
    private var hourlyMode: HourlyDisplayMode = .temperature

    init(previewCity: WeatherCity? = nil) {
        self.previewCity = previewCity
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var preferredStatusBarStyle: UIStatusBarStyle {
        .lightContent
    }

    // MARK: - 背景与滚动容器

    private let atmosphereView = WeatherAtmosphereView()
    private let scrollView = UIScrollView()
    private let refreshControl = WaterDropRefreshControl()
    private let contentStackView = UIStackView()

    // MARK: - 滚动吸顶简版头部（截图 2 同款）

    private let stickyHeaderView = UIView()
    private let stickyCityLabel = UILabel()
    private let stickySummaryLabel = UILabel()

    // MARK: - 顶部居中大头部（截图 1 同款）

    private let heroHeaderView = UIView()
    private let heroCityLabel = UILabel()
    private let heroTempLabel = UILabel()
    private let heroHighLowLabel = UILabel()
    private let heroFeelsLabel = UILabel()

    // MARK: - 卡片 0：天气预警（有异常时显示）

    private let alertCardView = WeatherGlassCardView()
    private let alertTitleLabel = UILabel()
    private let alertDetailLabel = UILabel()
    private let alertSourceLabel = UILabel()

    // MARK: - 卡片 1：AQI 彩虹条

    private let aqiCardView = WeatherGlassCardView()
    private let aqiTitleLabel = UILabel()
    private let aqiRainbowBar = AQIRainbowBarView()
    private let aqiDescLabel = UILabel()

    // MARK: - 卡片 2：24 小时预报

    private let hourlyCardView = WeatherGlassCardView()
    private let hourlySubtitleLabel = UILabel()
    private var hourlyModeButtons: [UIButton] = []
    private let hourlyScrollView = UIScrollView()
    private let hourlyStackView = UIStackView()

    // MARK: - 卡片 3：未来 7 天预报

    private let dailyCardView = WeatherGlassCardView()
    private let dailyStackView = UIStackView()

    // MARK: - 卡片 3.5：空气质量地图

    private let aqiMapCardView = WeatherGlassCardView()
    private let aqiMapView = MKMapView()
    private var currentAQIMapColor: UIColor = .systemGreen

    // MARK: - 卡片 4：环境指标卡片群

    private let feelsCardValueLabel = UILabel()
    private let feelsCardSubLabel = UILabel()
    private let avgTodayValueLabel = UILabel()
    private let avgWeekValueLabel = UILabel()
    private let precipValueLabel = UILabel()
    private let precipSubLabel = UILabel()
    private let visibilityValueLabel = UILabel()
    private let visibilitySubLabel = UILabel()
    private let humidityValueLabel = UILabel()
    private let humiditySubLabel = UILabel()
    private let pressureGaugeView = PressureGaugeView()
    private let windValueLabel = UILabel()
    private let windSubLabel = UILabel()
    private let uvValueLabel = UILabel()
    private let uvSubLabel = UILabel()
    private let sunValueLabel = UILabel()
    private let sunSubLabel = UILabel()

    // MARK: - 卡片 5：出行与穿衣建议

    private let adviceCardView = WeatherGlassCardView()
    private let adviceBodyLabel = UILabel()

    // MARK: - 预览模式顶部操作栏（× 关闭 / + 添加收藏）

    private let previewCloseButton = WeatherGlassCircleButton(symbolName: "xmark", accessibility: "关闭预览")
    private let previewAddButton = WeatherGlassCircleButton(symbolName: "plus", accessibility: "添加到我的城市")

    // MARK: - 底部悬浮毛玻璃操作栏

    private let bottomBarContainer = UIView()
    private let backCircleButton = WeatherGlassCircleButton(symbolName: "chevron.backward", accessibility: "返回")
    private let cityDotsPill = WeatherGlassCardView(cornerRadius: 22)
    private let cityDotsStack = UIStackView()
    private let cityListCircleButton = WeatherGlassCircleButton(symbolName: "list.bullet", accessibility: "城市管理")

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = .black
        setupAtmosphereBackdrop()
        setupScrollLayout()
        setupStickyHeader()
        setupHeroHeader()
        setupAlertCard()
        setupAQICard()
        setupHourlyCard()
        setupDailyCard()
        setupAQIMapCard()
        setupMetricsGrid()
        setupAdviceCard()

        if isPreviewMode {
            scrollView.contentInset.bottom = 28
            setupPreviewTopButtons()
        } else {
            setupBottomFloatingBar()
            setupCitySwipeGestures()
        }

        loadCachedAndRefresh()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
        setNeedsStatusBarAppearanceUpdate()
        rebuildCityDots()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            updateAtmosphere()
        }
    }

    // MARK: - 1. 全屏动态背景

    private func setupAtmosphereBackdrop() {
        atmosphereView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(atmosphereView)

        NSLayoutConstraint.activate([
            atmosphereView.topAnchor.constraint(equalTo: view.topAnchor),
            atmosphereView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            atmosphereView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            atmosphereView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        updateAtmosphere()
    }

    // MARK: - 2. 滚动骨架

    private func setupScrollLayout() {
        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = false
        scrollView.delegate = self
        scrollView.contentInsetAdjustmentBehavior = .always
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        refreshControl.tintColor = .white
        refreshControl.addTarget(self, action: #selector(manualRefreshTapped), for: .valueChanged)
        scrollView.refreshControl = refreshControl

        view.addSubview(scrollView)

        contentStackView.axis = .vertical
        contentStackView.spacing = 14
        contentStackView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStackView)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentStackView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 18),
            contentStackView.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 16),
            contentStackView.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -16),
            contentStackView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -92),
        ])
    }

    // MARK: - 3. 滚动吸顶简版标题

    private func setupStickyHeader() {
        stickyHeaderView.alpha = 0
        stickyHeaderView.isUserInteractionEnabled = false
        stickyHeaderView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stickyHeaderView)

        stickyCityLabel.font = .systemFont(ofSize: 22, weight: .medium)
        stickyCityLabel.textColor = .white
        stickyCityLabel.textAlignment = .center
        stickyCityLabel.translatesAutoresizingMaskIntoConstraints = false

        stickySummaryLabel.font = .systemFont(ofSize: 14, weight: .medium)
        stickySummaryLabel.textColor = UIColor.white.withAlphaComponent(0.9)
        stickySummaryLabel.textAlignment = .center
        stickySummaryLabel.translatesAutoresizingMaskIntoConstraints = false

        stickyHeaderView.addSubview(stickyCityLabel)
        stickyHeaderView.addSubview(stickySummaryLabel)

        NSLayoutConstraint.activate([
            stickyHeaderView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 4),
            stickyHeaderView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            stickyHeaderView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),

            stickyCityLabel.topAnchor.constraint(equalTo: stickyHeaderView.topAnchor),
            stickyCityLabel.centerXAnchor.constraint(equalTo: stickyHeaderView.centerXAnchor),

            stickySummaryLabel.topAnchor.constraint(equalTo: stickyCityLabel.bottomAnchor, constant: 2),
            stickySummaryLabel.centerXAnchor.constraint(equalTo: stickyHeaderView.centerXAnchor),
            stickySummaryLabel.bottomAnchor.constraint(equalTo: stickyHeaderView.bottomAnchor, constant: -6),
        ])
    }

    // MARK: - 4. 顶部居中大头部

    private func setupHeroHeader() {
        heroHeaderView.translatesAutoresizingMaskIntoConstraints = false

        heroCityLabel.text = currentCity?.name ?? "正在定位"
        heroCityLabel.font = .systemFont(ofSize: 28, weight: .regular)
        heroCityLabel.textColor = .white
        heroCityLabel.textAlignment = .center
        heroCityLabel.translatesAutoresizingMaskIntoConstraints = false

        heroTempLabel.text = "--°"
        heroTempLabel.font = .monospacedDigitSystemFont(ofSize: 84, weight: .thin)
        heroTempLabel.textColor = .white
        heroTempLabel.textAlignment = .center
        heroTempLabel.translatesAutoresizingMaskIntoConstraints = false

        heroHighLowLabel.text = "最高 --°  最低 --°"
        heroHighLowLabel.font = .systemFont(ofSize: 17, weight: .medium)
        heroHighLowLabel.textColor = .white
        heroHighLowLabel.textAlignment = .center
        heroHighLowLabel.translatesAutoresizingMaskIntoConstraints = false

        heroFeelsLabel.text = "正在获取天气..."
        heroFeelsLabel.font = .systemFont(ofSize: 14, weight: .regular)
        heroFeelsLabel.textColor = UIColor.white.withAlphaComponent(0.88)
        heroFeelsLabel.textAlignment = .center
        heroFeelsLabel.translatesAutoresizingMaskIntoConstraints = false

        heroHeaderView.addSubview(heroCityLabel)
        heroHeaderView.addSubview(heroTempLabel)
        heroHeaderView.addSubview(heroHighLowLabel)
        heroHeaderView.addSubview(heroFeelsLabel)

        NSLayoutConstraint.activate([
            heroCityLabel.topAnchor.constraint(equalTo: heroHeaderView.topAnchor, constant: 18),
            heroCityLabel.centerXAnchor.constraint(equalTo: heroHeaderView.centerXAnchor),

            heroTempLabel.topAnchor.constraint(equalTo: heroCityLabel.bottomAnchor, constant: -2),
            heroTempLabel.centerXAnchor.constraint(equalTo: heroHeaderView.centerXAnchor, constant: 8),

            heroHighLowLabel.topAnchor.constraint(equalTo: heroTempLabel.bottomAnchor, constant: 2),
            heroHighLowLabel.centerXAnchor.constraint(equalTo: heroHeaderView.centerXAnchor),

            heroFeelsLabel.topAnchor.constraint(equalTo: heroHighLowLabel.bottomAnchor, constant: 4),
            heroFeelsLabel.centerXAnchor.constraint(equalTo: heroHeaderView.centerXAnchor),
            heroFeelsLabel.bottomAnchor.constraint(equalTo: heroHeaderView.bottomAnchor, constant: -14),
        ])

        contentStackView.addArrangedSubview(heroHeaderView)
    }

    // MARK: - 4.5 天气预警卡片

    private func setupAlertCard() {
        alertCardView.isHidden = true
        alertCardView.translatesAutoresizingMaskIntoConstraints = false

        let icon = UIImageView(
            image: UIImage(
                systemName: "exclamationmark.triangle.fill",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)
            )
        )
        icon.tintColor = .white
        icon.contentMode = .scaleAspectFit
        icon.translatesAutoresizingMaskIntoConstraints = false

        alertTitleLabel.font = .systemFont(ofSize: 16, weight: .semibold)
        alertTitleLabel.textColor = .white
        alertTitleLabel.translatesAutoresizingMaskIntoConstraints = false

        alertDetailLabel.font = .systemFont(ofSize: 13)
        alertDetailLabel.textColor = UIColor.white.withAlphaComponent(0.9)
        alertDetailLabel.numberOfLines = 0
        alertDetailLabel.translatesAutoresizingMaskIntoConstraints = false

        alertSourceLabel.font = .systemFont(ofSize: 11)
        alertSourceLabel.textColor = UIColor.white.withAlphaComponent(0.62)
        alertSourceLabel.translatesAutoresizingMaskIntoConstraints = false

        let body = alertCardView.contentView
        body.addSubview(icon)
        body.addSubview(alertTitleLabel)
        body.addSubview(alertDetailLabel)
        body.addSubview(alertSourceLabel)

        NSLayoutConstraint.activate([
            icon.topAnchor.constraint(equalTo: body.topAnchor, constant: 15),
            icon.leadingAnchor.constraint(equalTo: body.leadingAnchor, constant: 16),
            icon.widthAnchor.constraint(equalToConstant: 18),
            icon.heightAnchor.constraint(equalToConstant: 18),

            alertTitleLabel.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 6),
            alertTitleLabel.centerYAnchor.constraint(equalTo: icon.centerYAnchor),
            alertTitleLabel.trailingAnchor.constraint(equalTo: body.trailingAnchor, constant: -16),

            alertDetailLabel.topAnchor.constraint(equalTo: icon.bottomAnchor, constant: 8),
            alertDetailLabel.leadingAnchor.constraint(equalTo: body.leadingAnchor, constant: 16),
            alertDetailLabel.trailingAnchor.constraint(equalTo: body.trailingAnchor, constant: -16),

            alertSourceLabel.topAnchor.constraint(equalTo: alertDetailLabel.bottomAnchor, constant: 6),
            alertSourceLabel.leadingAnchor.constraint(equalTo: body.leadingAnchor, constant: 16),
            alertSourceLabel.trailingAnchor.constraint(equalTo: body.trailingAnchor, constant: -16),
            alertSourceLabel.bottomAnchor.constraint(equalTo: body.bottomAnchor, constant: -14),
        ])

        contentStackView.addArrangedSubview(alertCardView)
    }

    // MARK: - 5. AQI 彩虹条卡片

    private func setupAQICard() {
        aqiCardView.translatesAutoresizingMaskIntoConstraints = false

        aqiTitleLabel.text = "--"
        aqiTitleLabel.font = .monospacedDigitSystemFont(ofSize: 18, weight: .semibold)
        aqiTitleLabel.textColor = .white
        aqiTitleLabel.translatesAutoresizingMaskIntoConstraints = false

        aqiRainbowBar.translatesAutoresizingMaskIntoConstraints = false

        aqiDescLabel.text = "空气质量数据加载中..."
        aqiDescLabel.font = .systemFont(ofSize: 12)
        aqiDescLabel.textColor = UIColor.white.withAlphaComponent(0.85)
        aqiDescLabel.translatesAutoresizingMaskIntoConstraints = false

        let body = aqiCardView.contentView
        body.addSubview(aqiTitleLabel)
        body.addSubview(aqiRainbowBar)
        body.addSubview(aqiDescLabel)

        NSLayoutConstraint.activate([
            aqiTitleLabel.topAnchor.constraint(equalTo: body.topAnchor, constant: 14),
            aqiTitleLabel.leadingAnchor.constraint(equalTo: body.leadingAnchor, constant: 16),
            aqiTitleLabel.trailingAnchor.constraint(equalTo: body.trailingAnchor, constant: -16),

            aqiRainbowBar.topAnchor.constraint(equalTo: aqiTitleLabel.bottomAnchor, constant: 12),
            aqiRainbowBar.leadingAnchor.constraint(equalTo: body.leadingAnchor, constant: 16),
            aqiRainbowBar.trailingAnchor.constraint(equalTo: body.trailingAnchor, constant: -16),
            aqiRainbowBar.heightAnchor.constraint(equalToConstant: 8),

            aqiDescLabel.topAnchor.constraint(equalTo: aqiRainbowBar.bottomAnchor, constant: 10),
            aqiDescLabel.leadingAnchor.constraint(equalTo: body.leadingAnchor, constant: 16),
            aqiDescLabel.trailingAnchor.constraint(equalTo: body.trailingAnchor, constant: -16),
            aqiDescLabel.bottomAnchor.constraint(equalTo: body.bottomAnchor, constant: -14),
        ])

        contentStackView.addArrangedSubview(aqiCardView)
    }

    // MARK: - 6. 24 小时逐小时预报卡片（含 气温/降水/风速 3 态胶囊）

    private func setupHourlyCard() {
        hourlyCardView.translatesAutoresizingMaskIntoConstraints = false

        let header = UIView()
        header.translatesAutoresizingMaskIntoConstraints = false

        let titleLbl = UILabel()
        titleLbl.text = "天气状况"
        titleLbl.font = .systemFont(ofSize: 13, weight: .semibold)
        titleLbl.textColor = UIColor.white.withAlphaComponent(0.9)
        titleLbl.translatesAutoresizingMaskIntoConstraints = false

        hourlySubtitleLabel.text = hourlyMode.subtitle
        hourlySubtitleLabel.font = .systemFont(ofSize: 11)
        hourlySubtitleLabel.textColor = UIColor.white.withAlphaComponent(0.68)
        hourlySubtitleLabel.translatesAutoresizingMaskIntoConstraints = false

        let capsule = UIView()
        capsule.backgroundColor = UIColor.black.withAlphaComponent(0.18)
        capsule.layer.cornerRadius = 15
        capsule.layer.borderWidth = 0.5
        capsule.layer.borderColor = UIColor.white.withAlphaComponent(0.18).cgColor
        capsule.translatesAutoresizingMaskIntoConstraints = false

        let capsuleStack = UIStackView()
        capsuleStack.axis = .horizontal
        capsuleStack.distribution = .fillEqually
        capsuleStack.spacing = 2
        capsuleStack.translatesAutoresizingMaskIntoConstraints = false
        capsule.addSubview(capsuleStack)

        let btnConfig = UIImage.SymbolConfiguration(pointSize: 12, weight: .medium)
        hourlyModeButtons = HourlyDisplayMode.allCases.map { mode in
            let btn = UIButton(type: .system)
            btn.tag = mode.rawValue
            btn.setImage(UIImage(systemName: mode.symbolName, withConfiguration: btnConfig), for: .normal)
            btn.tintColor = .white
            btn.layer.cornerRadius = 13
            btn.addTarget(self, action: #selector(hourlyModeButtonTapped(_:)), for: .touchUpInside)
            capsuleStack.addArrangedSubview(btn)
            return btn
        }
        updateHourlyModeCapsuleUI()

        header.addSubview(titleLbl)
        header.addSubview(hourlySubtitleLabel)
        header.addSubview(capsule)

        NSLayoutConstraint.activate([
            titleLbl.topAnchor.constraint(equalTo: header.topAnchor),
            titleLbl.leadingAnchor.constraint(equalTo: header.leadingAnchor),

            hourlySubtitleLabel.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 2),
            hourlySubtitleLabel.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            hourlySubtitleLabel.bottomAnchor.constraint(equalTo: header.bottomAnchor),

            capsule.trailingAnchor.constraint(equalTo: header.trailingAnchor),
            capsule.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            capsule.widthAnchor.constraint(equalToConstant: 108),
            capsule.heightAnchor.constraint(equalToConstant: 30),

            capsuleStack.topAnchor.constraint(equalTo: capsule.topAnchor, constant: 2),
            capsuleStack.leadingAnchor.constraint(equalTo: capsule.leadingAnchor, constant: 2),
            capsuleStack.trailingAnchor.constraint(equalTo: capsule.trailingAnchor, constant: -2),
            capsuleStack.bottomAnchor.constraint(equalTo: capsule.bottomAnchor, constant: -2),
        ])

        hourlyScrollView.showsHorizontalScrollIndicator = false
        hourlyScrollView.translatesAutoresizingMaskIntoConstraints = false

        hourlyStackView.axis = .horizontal
        hourlyStackView.spacing = 12
        hourlyStackView.translatesAutoresizingMaskIntoConstraints = false
        hourlyScrollView.addSubview(hourlyStackView)

        let body = hourlyCardView.contentView
        body.addSubview(header)
        body.addSubview(hourlyScrollView)

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: body.topAnchor, constant: 14),
            header.leadingAnchor.constraint(equalTo: body.leadingAnchor, constant: 16),
            header.trailingAnchor.constraint(equalTo: body.trailingAnchor, constant: -16),

            hourlyScrollView.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 12),
            hourlyScrollView.leadingAnchor.constraint(equalTo: body.leadingAnchor, constant: 12),
            hourlyScrollView.trailingAnchor.constraint(equalTo: body.trailingAnchor, constant: -12),
            hourlyScrollView.heightAnchor.constraint(equalToConstant: 96),
            hourlyScrollView.bottomAnchor.constraint(equalTo: body.bottomAnchor, constant: -14),

            hourlyStackView.topAnchor.constraint(equalTo: hourlyScrollView.contentLayoutGuide.topAnchor),
            hourlyStackView.leadingAnchor.constraint(equalTo: hourlyScrollView.contentLayoutGuide.leadingAnchor, constant: 4),
            hourlyStackView.trailingAnchor.constraint(equalTo: hourlyScrollView.contentLayoutGuide.trailingAnchor, constant: -4),
            hourlyStackView.bottomAnchor.constraint(equalTo: hourlyScrollView.contentLayoutGuide.bottomAnchor),
            hourlyStackView.heightAnchor.constraint(equalTo: hourlyScrollView.frameLayoutGuide.heightAnchor),
        ])

        contentStackView.addArrangedSubview(hourlyCardView)
    }

    private func updateHourlyModeCapsuleUI() {
        hourlySubtitleLabel.text = hourlyMode.subtitle
        for btn in hourlyModeButtons {
            let isSelected = btn.tag == hourlyMode.rawValue
            btn.backgroundColor = isSelected ? UIColor.white.withAlphaComponent(0.24) : .clear
            btn.tintColor = isSelected ? .white : UIColor.white.withAlphaComponent(0.68)
        }
    }

    @objc private func hourlyModeButtonTapped(_ sender: UIButton) {
        guard let mode = HourlyDisplayMode(rawValue: sender.tag), mode != hourlyMode else { return }
        hourlyMode = mode
        updateHourlyModeCapsuleUI()
        if let snapshot = currentSnapshot {
            renderHourly(snapshot)
        }
    }

    // MARK: - 7. 未来 7 天预报卡片

    private func setupDailyCard() {
        dailyCardView.translatesAutoresizingMaskIntoConstraints = false

        let header = makeGlassCardHeader(title: "7 日天气预报", subtitle: nil)
        dailyStackView.axis = .vertical
        dailyStackView.spacing = 0
        dailyStackView.translatesAutoresizingMaskIntoConstraints = false

        let body = dailyCardView.contentView
        body.addSubview(header)
        body.addSubview(dailyStackView)

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: body.topAnchor, constant: 14),
            header.leadingAnchor.constraint(equalTo: body.leadingAnchor, constant: 16),
            header.trailingAnchor.constraint(equalTo: body.trailingAnchor, constant: -16),

            dailyStackView.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 8),
            dailyStackView.leadingAnchor.constraint(equalTo: body.leadingAnchor, constant: 16),
            dailyStackView.trailingAnchor.constraint(equalTo: body.trailingAnchor, constant: -16),
            dailyStackView.bottomAnchor.constraint(equalTo: body.bottomAnchor, constant: -10),
        ])

        contentStackView.addArrangedSubview(dailyCardView)
    }

    // MARK: - 7.5 空气质量地图卡片（截图同款）

    private func setupAQIMapCard() {
        aqiMapCardView.translatesAutoresizingMaskIntoConstraints = false

        let header = UIView()
        header.translatesAutoresizingMaskIntoConstraints = false

        let icon = UIImageView(
            image: UIImage(
                systemName: "aqi.medium",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .medium)
            )
        )
        icon.tintColor = UIColor.white.withAlphaComponent(0.75)
        icon.contentMode = .scaleAspectFit
        icon.translatesAutoresizingMaskIntoConstraints = false

        let titleLbl = UILabel()
        titleLbl.text = "空气质量地图"
        titleLbl.font = .systemFont(ofSize: 13, weight: .semibold)
        titleLbl.textColor = UIColor.white.withAlphaComponent(0.82)
        titleLbl.translatesAutoresizingMaskIntoConstraints = false

        let expandIcon = UIImageView(
            image: UIImage(
                systemName: "arrow.up.left.and.arrow.down.right",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .semibold)
            )
        )
        expandIcon.tintColor = UIColor.white.withAlphaComponent(0.6)
        expandIcon.contentMode = .scaleAspectFit
        expandIcon.translatesAutoresizingMaskIntoConstraints = false

        header.addSubview(icon)
        header.addSubview(titleLbl)
        header.addSubview(expandIcon)

        aqiMapView.mapType = .mutedStandard
        aqiMapView.pointOfInterestFilter = .excludingAll
        aqiMapView.showsBuildings = false
        aqiMapView.layer.cornerRadius = 14
        aqiMapView.clipsToBounds = true
        aqiMapView.isScrollEnabled = false
        aqiMapView.isZoomEnabled = false
        aqiMapView.isRotateEnabled = false
        aqiMapView.isPitchEnabled = false
        aqiMapView.showsCompass = false
        aqiMapView.showsScale = false
        aqiMapView.delegate = self
        aqiMapView.translatesAutoresizingMaskIntoConstraints = false

        let tap = UITapGestureRecognizer(target: self, action: #selector(openFullScreenAQIMapTapped))
        aqiMapCardView.addGestureRecognizer(tap)

        let body = aqiMapCardView.contentView
        body.addSubview(header)
        body.addSubview(aqiMapView)

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: body.topAnchor, constant: 13),
            header.leadingAnchor.constraint(equalTo: body.leadingAnchor, constant: 16),
            header.trailingAnchor.constraint(equalTo: body.trailingAnchor, constant: -16),
            header.heightAnchor.constraint(equalToConstant: 18),

            icon.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            icon.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: 16),
            icon.heightAnchor.constraint(equalToConstant: 16),

            titleLbl.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 6),
            titleLbl.centerYAnchor.constraint(equalTo: header.centerYAnchor),

            expandIcon.trailingAnchor.constraint(equalTo: header.trailingAnchor),
            expandIcon.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            expandIcon.widthAnchor.constraint(equalToConstant: 14),
            expandIcon.heightAnchor.constraint(equalToConstant: 14),

            aqiMapView.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 10),
            aqiMapView.leadingAnchor.constraint(equalTo: body.leadingAnchor, constant: 12),
            aqiMapView.trailingAnchor.constraint(equalTo: body.trailingAnchor, constant: -12),
            aqiMapView.heightAnchor.constraint(equalToConstant: 268),
            aqiMapView.bottomAnchor.constraint(equalTo: body.bottomAnchor, constant: -12),
        ])

        contentStackView.addArrangedSubview(aqiMapCardView)
    }

    private func updateAQIMap(for snapshot: WeatherSnapshot) {
        let coord = CLLocationCoordinate2D(latitude: snapshot.city.latitude, longitude: snapshot.city.longitude)
        let region = MKCoordinateRegion(
            center: coord,
            span: MKCoordinateSpan(latitudeDelta: 0.42, longitudeDelta: 0.42)
        )
        aqiMapView.setRegion(region, animated: false)

        let aqi = snapshot.aqi ?? 30
        currentAQIMapColor = Self.aqiMapColor(for: aqi)

        aqiMapView.removeOverlays(aqiMapView.overlays)
        aqiMapView.removeAnnotations(aqiMapView.annotations)

        let cloudOverlay = AQICloudOverlay.makeMetropolitanCloud(center: coord, tintColor: currentAQIMapColor)
        // 放在 .aboveRoads 层级，让城市/行政区地名标签清晰浮在空气质量色块之上（与苹果天气一致）
        aqiMapView.addOverlay(cloudOverlay, level: .aboveRoads)

        let annotation = AQIAnnotation(coordinate: coord, aqi: aqi, cityName: snapshot.city.name)
        aqiMapView.addAnnotation(annotation)
    }

    @objc private func openFullScreenAQIMapTapped() {
        guard let snapshot = currentSnapshot else { return }
        let detailVC = AQIFullScreenMapViewController(snapshot: snapshot)
        detailVC.modalPresentationStyle = .pageSheet
        if let sheet = detailVC.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }
        present(detailVC, animated: true)
    }

    fileprivate static func aqiMapColor(for aqi: Int) -> UIColor {
        switch aqi {
        case ...50:
            UIColor(red: 0.08, green: 0.88, blue: 0.45, alpha: 1)
        case 51 ... 100:
            UIColor(red: 0.98, green: 0.82, blue: 0.16, alpha: 1)
        case 101 ... 150:
            UIColor(red: 1.00, green: 0.56, blue: 0.16, alpha: 1)
        case 151 ... 200:
            UIColor(red: 0.96, green: 0.28, blue: 0.30, alpha: 1)
        default:
            UIColor(red: 0.68, green: 0.30, blue: 0.88, alpha: 1)
        }
    }

    // MARK: - 8. 环境指标毛玻璃宫格（截图同款 6 卡 + 风速/紫外线/日出日落）

    private func setupMetricsGrid() {
        let row1 = UIStackView(arrangedSubviews: [
            makeMetricGlassCard(icon: "thermometer.medium", title: "体感温度", valueLabel: feelsCardValueLabel, subLabel: feelsCardSubLabel),
            makeAverageGlassCard(),
        ])
        row1.axis = .horizontal
        row1.distribution = .fillEqually
        row1.spacing = 12

        let row2 = UIStackView(arrangedSubviews: [
            makeMetricGlassCard(icon: "drop.fill", title: "降水", valueLabel: precipValueLabel, subLabel: precipSubLabel),
            makeMetricGlassCard(icon: "eye.fill", title: "能见度", valueLabel: visibilityValueLabel, subLabel: visibilitySubLabel),
        ])
        row2.axis = .horizontal
        row2.distribution = .fillEqually
        row2.spacing = 12

        let row3 = UIStackView(arrangedSubviews: [
            makeMetricGlassCard(icon: "humidity.fill", title: "湿度", valueLabel: humidityValueLabel, subLabel: humiditySubLabel),
            makePressureGlassCard(),
        ])
        row3.axis = .horizontal
        row3.distribution = .fillEqually
        row3.spacing = 12

        let row4 = UIStackView(arrangedSubviews: [
            makeMetricGlassCard(icon: "wind", title: "风速风向", valueLabel: windValueLabel, subLabel: windSubLabel),
            makeMetricGlassCard(icon: "sun.max.fill", title: "紫外线", valueLabel: uvValueLabel, subLabel: uvSubLabel),
        ])
        row4.axis = .horizontal
        row4.distribution = .fillEqually
        row4.spacing = 12

        let sunCard = makeMetricGlassCard(icon: "sunrise.fill", title: "日出 / 日落", valueLabel: sunValueLabel, subLabel: sunSubLabel)

        contentStackView.addArrangedSubview(row1)
        contentStackView.addArrangedSubview(row2)
        contentStackView.addArrangedSubview(row3)
        contentStackView.addArrangedSubview(row4)
        contentStackView.addArrangedSubview(sunCard)
    }

    private func makeAverageGlassCard() -> UIView {
        let card = WeatherGlassCardView()
        let body = card.contentView

        let iconView = UIImageView(image: UIImage(systemName: "chart.line.uptrend.xyaxis"))
        iconView.tintColor = UIColor.white.withAlphaComponent(0.75)
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = UILabel()
        titleLabel.text = "平均"
        titleLabel.font = .systemFont(ofSize: 12, weight: .medium)
        titleLabel.textColor = UIColor.white.withAlphaComponent(0.75)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        let todayKey = UILabel()
        todayKey.text = "今天"
        todayKey.font = .systemFont(ofSize: 13)
        todayKey.textColor = UIColor.white.withAlphaComponent(0.8)

        avgTodayValueLabel.text = "最高 --°"
        avgTodayValueLabel.font = .monospacedDigitSystemFont(ofSize: 13, weight: .semibold)
        avgTodayValueLabel.textColor = .white
        avgTodayValueLabel.textAlignment = .right

        let rowA = UIStackView(arrangedSubviews: [todayKey, avgTodayValueLabel])
        rowA.axis = .horizontal
        rowA.distribution = .equalSpacing
        rowA.translatesAutoresizingMaskIntoConstraints = false

        let avgKey = UILabel()
        avgKey.text = "7日均值"
        avgKey.font = .systemFont(ofSize: 13)
        avgKey.textColor = UIColor.white.withAlphaComponent(0.8)

        avgWeekValueLabel.text = "最高 --°"
        avgWeekValueLabel.font = .monospacedDigitSystemFont(ofSize: 13, weight: .semibold)
        avgWeekValueLabel.textColor = .white
        avgWeekValueLabel.textAlignment = .right

        let rowB = UIStackView(arrangedSubviews: [avgKey, avgWeekValueLabel])
        rowB.axis = .horizontal
        rowB.distribution = .equalSpacing
        rowB.translatesAutoresizingMaskIntoConstraints = false

        body.addSubview(iconView)
        body.addSubview(titleLabel)
        body.addSubview(rowA)
        body.addSubview(rowB)

        NSLayoutConstraint.activate([
            iconView.topAnchor.constraint(equalTo: body.topAnchor, constant: 14),
            iconView.leadingAnchor.constraint(equalTo: body.leadingAnchor, constant: 14),
            iconView.widthAnchor.constraint(equalToConstant: 14),
            iconView.heightAnchor.constraint(equalToConstant: 14),

            titleLabel.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 5),
            titleLabel.centerYAnchor.constraint(equalTo: iconView.centerYAnchor),

            rowA.topAnchor.constraint(equalTo: iconView.bottomAnchor, constant: 18),
            rowA.leadingAnchor.constraint(equalTo: body.leadingAnchor, constant: 14),
            rowA.trailingAnchor.constraint(equalTo: body.trailingAnchor, constant: -14),

            rowB.topAnchor.constraint(equalTo: rowA.bottomAnchor, constant: 8),
            rowB.leadingAnchor.constraint(equalTo: body.leadingAnchor, constant: 14),
            rowB.trailingAnchor.constraint(equalTo: body.trailingAnchor, constant: -14),
            rowB.bottomAnchor.constraint(lessThanOrEqualTo: body.bottomAnchor, constant: -14),
        ])

        return card
    }

    private func makePressureGlassCard() -> UIView {
        let card = WeatherGlassCardView()
        let body = card.contentView

        let iconView = UIImageView(image: UIImage(systemName: "gauge.medium"))
        iconView.tintColor = UIColor.white.withAlphaComponent(0.75)
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = UILabel()
        titleLabel.text = "气压"
        titleLabel.font = .systemFont(ofSize: 12, weight: .medium)
        titleLabel.textColor = UIColor.white.withAlphaComponent(0.75)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        pressureGaugeView.translatesAutoresizingMaskIntoConstraints = false

        body.addSubview(iconView)
        body.addSubview(titleLabel)
        body.addSubview(pressureGaugeView)

        NSLayoutConstraint.activate([
            iconView.topAnchor.constraint(equalTo: body.topAnchor, constant: 14),
            iconView.leadingAnchor.constraint(equalTo: body.leadingAnchor, constant: 14),
            iconView.widthAnchor.constraint(equalToConstant: 14),
            iconView.heightAnchor.constraint(equalToConstant: 14),

            titleLabel.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 5),
            titleLabel.centerYAnchor.constraint(equalTo: iconView.centerYAnchor),

            pressureGaugeView.topAnchor.constraint(equalTo: iconView.bottomAnchor, constant: 8),
            pressureGaugeView.centerXAnchor.constraint(equalTo: body.centerXAnchor),
            pressureGaugeView.widthAnchor.constraint(equalToConstant: 112),
            pressureGaugeView.heightAnchor.constraint(equalToConstant: 96),
            pressureGaugeView.bottomAnchor.constraint(equalTo: body.bottomAnchor, constant: -10),
        ])

        return card
    }

    private func makeMetricGlassCard(
        icon: String,
        title: String,
        valueLabel: UILabel,
        subLabel: UILabel
    ) -> UIView {
        let card = WeatherGlassCardView()
        let body = card.contentView

        let iconView = UIImageView(image: UIImage(systemName: icon))
        iconView.tintColor = UIColor.white.withAlphaComponent(0.75)
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = .systemFont(ofSize: 12, weight: .medium)
        titleLabel.textColor = UIColor.white.withAlphaComponent(0.75)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        valueLabel.text = "--"
        valueLabel.font = .monospacedDigitSystemFont(ofSize: 20, weight: .semibold)
        valueLabel.textColor = .white
        valueLabel.adjustsFontSizeToFitWidth = true
        valueLabel.minimumScaleFactor = 0.8
        valueLabel.translatesAutoresizingMaskIntoConstraints = false

        subLabel.text = "—"
        subLabel.font = .systemFont(ofSize: 11)
        subLabel.textColor = UIColor.white.withAlphaComponent(0.75)
        subLabel.numberOfLines = 2
        subLabel.translatesAutoresizingMaskIntoConstraints = false

        body.addSubview(iconView)
        body.addSubview(titleLabel)
        body.addSubview(valueLabel)
        body.addSubview(subLabel)

        NSLayoutConstraint.activate([
            iconView.topAnchor.constraint(equalTo: body.topAnchor, constant: 14),
            iconView.leadingAnchor.constraint(equalTo: body.leadingAnchor, constant: 14),
            iconView.widthAnchor.constraint(equalToConstant: 14),
            iconView.heightAnchor.constraint(equalToConstant: 14),

            titleLabel.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 5),
            titleLabel.centerYAnchor.constraint(equalTo: iconView.centerYAnchor),

            valueLabel.topAnchor.constraint(equalTo: iconView.bottomAnchor, constant: 10),
            valueLabel.leadingAnchor.constraint(equalTo: body.leadingAnchor, constant: 14),
            valueLabel.trailingAnchor.constraint(equalTo: body.trailingAnchor, constant: -14),

            subLabel.topAnchor.constraint(equalTo: valueLabel.bottomAnchor, constant: 4),
            subLabel.leadingAnchor.constraint(equalTo: body.leadingAnchor, constant: 14),
            subLabel.trailingAnchor.constraint(equalTo: body.trailingAnchor, constant: -14),
            subLabel.bottomAnchor.constraint(equalTo: body.bottomAnchor, constant: -14),
        ])

        return card
    }

    // MARK: - 9. 出行与穿衣建议卡

    private func setupAdviceCard() {
        adviceCardView.translatesAutoresizingMaskIntoConstraints = false
        let header = makeGlassCardHeader(title: "今日出行与穿衣建议", subtitle: nil)

        adviceBodyLabel.text = "正在生成今日穿衣与出行建议..."
        adviceBodyLabel.font = .systemFont(ofSize: 13)
        adviceBodyLabel.textColor = UIColor.white.withAlphaComponent(0.90)
        adviceBodyLabel.numberOfLines = 0
        adviceBodyLabel.translatesAutoresizingMaskIntoConstraints = false

        let body = adviceCardView.contentView
        body.addSubview(header)
        body.addSubview(adviceBodyLabel)

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: body.topAnchor, constant: 14),
            header.leadingAnchor.constraint(equalTo: body.leadingAnchor, constant: 16),
            header.trailingAnchor.constraint(equalTo: body.trailingAnchor, constant: -16),

            adviceBodyLabel.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 8),
            adviceBodyLabel.leadingAnchor.constraint(equalTo: body.leadingAnchor, constant: 16),
            adviceBodyLabel.trailingAnchor.constraint(equalTo: body.trailingAnchor, constant: -16),
            adviceBodyLabel.bottomAnchor.constraint(equalTo: body.bottomAnchor, constant: -14),
        ])

        contentStackView.addArrangedSubview(adviceCardView)
    }

    // MARK: - 10. 预览模式顶部 × / + 按钮（截图同款）

    private func setupPreviewTopButtons() {
        previewCloseButton.addTarget(self, action: #selector(closePreviewTapped), for: .touchUpInside)
        previewAddButton.addTarget(self, action: #selector(addPreviewCityTapped), for: .touchUpInside)

        view.addSubview(previewCloseButton)
        view.addSubview(previewAddButton)

        NSLayoutConstraint.activate([
            previewCloseButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            previewCloseButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 18),
            previewCloseButton.widthAnchor.constraint(equalToConstant: 42),
            previewCloseButton.heightAnchor.constraint(equalToConstant: 42),

            previewAddButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            previewAddButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -18),
            previewAddButton.widthAnchor.constraint(equalToConstant: 42),
            previewAddButton.heightAnchor.constraint(equalToConstant: 42),
        ])
    }

    @objc private func closePreviewTapped() {
        dismiss(animated: true)
    }

    @objc private func addPreviewCityTapped() {
        guard let city = previewCity else { return }
        WeatherDataStore.shared.setActiveCity(city)
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
        dismiss(animated: true) { [weak self] in
            self?.onAddPreviewCity?(city)
        }
    }

    // MARK: - 10. 底部悬浮毛玻璃栏（截图同款）

    private func setupBottomFloatingBar() {
        bottomBarContainer.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(bottomBarContainer)

        backCircleButton.addTarget(self, action: #selector(backTapped), for: .touchUpInside)
        cityListCircleButton.addTarget(self, action: #selector(openCityManagementTapped), for: .touchUpInside)

        cityDotsPill.translatesAutoresizingMaskIntoConstraints = false
        let pillTap = UITapGestureRecognizer(target: self, action: #selector(cycleNextSavedCityTapped))
        cityDotsPill.addGestureRecognizer(pillTap)

        cityDotsStack.axis = .horizontal
        cityDotsStack.alignment = .center
        cityDotsStack.spacing = 8
        cityDotsStack.isUserInteractionEnabled = false
        cityDotsStack.translatesAutoresizingMaskIntoConstraints = false
        cityDotsPill.contentView.addSubview(cityDotsStack)

        bottomBarContainer.addSubview(backCircleButton)
        bottomBarContainer.addSubview(cityDotsPill)
        bottomBarContainer.addSubview(cityListCircleButton)

        NSLayoutConstraint.activate([
            bottomBarContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            bottomBarContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            bottomBarContainer.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -8),
            bottomBarContainer.heightAnchor.constraint(equalToConstant: 46),

            backCircleButton.leadingAnchor.constraint(equalTo: bottomBarContainer.leadingAnchor),
            backCircleButton.centerYAnchor.constraint(equalTo: bottomBarContainer.centerYAnchor),
            backCircleButton.widthAnchor.constraint(equalToConstant: 44),
            backCircleButton.heightAnchor.constraint(equalToConstant: 44),

            cityListCircleButton.trailingAnchor.constraint(equalTo: bottomBarContainer.trailingAnchor),
            cityListCircleButton.centerYAnchor.constraint(equalTo: bottomBarContainer.centerYAnchor),
            cityListCircleButton.widthAnchor.constraint(equalToConstant: 44),
            cityListCircleButton.heightAnchor.constraint(equalToConstant: 44),

            cityDotsPill.centerXAnchor.constraint(equalTo: bottomBarContainer.centerXAnchor),
            cityDotsPill.centerYAnchor.constraint(equalTo: bottomBarContainer.centerYAnchor),
            cityDotsPill.heightAnchor.constraint(equalToConstant: 40),

            cityDotsStack.topAnchor.constraint(equalTo: cityDotsPill.contentView.topAnchor),
            cityDotsStack.bottomAnchor.constraint(equalTo: cityDotsPill.contentView.bottomAnchor),
            cityDotsStack.leadingAnchor.constraint(equalTo: cityDotsPill.contentView.leadingAnchor, constant: 18),
            cityDotsStack.trailingAnchor.constraint(equalTo: cityDotsPill.contentView.trailingAnchor, constant: -18),
        ])

        rebuildCityDots()
    }

    private func setupCitySwipeGestures() {
        let swipeLeft = UISwipeGestureRecognizer(target: self, action: #selector(handleSwipeLeft))
        swipeLeft.direction = .left
        swipeLeft.delegate = self

        let swipeRight = UISwipeGestureRecognizer(target: self, action: #selector(handleSwipeRight))
        swipeRight.direction = .right
        swipeRight.delegate = self

        view.addGestureRecognizer(swipeLeft)
        view.addGestureRecognizer(swipeRight)
    }

    private func rebuildCityDots() {
        for view in cityDotsStack.arrangedSubviews {
            cityDotsStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }

        let cities = WeatherDataStore.shared.savedCities()
        for city in cities {
            let isCurrent = city.id == currentCity?.id
            if city.isCurrentLocation {
                let locIcon = UIImageView(
                    image: UIImage(
                        systemName: "location.fill",
                        withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .semibold)
                    )
                )
                locIcon.tintColor = isCurrent ? .white : UIColor.white.withAlphaComponent(0.45)
                locIcon.contentMode = .scaleAspectFit
                locIcon.widthAnchor.constraint(equalToConstant: 12).isActive = true
                locIcon.heightAnchor.constraint(equalToConstant: 12).isActive = true
                cityDotsStack.addArrangedSubview(locIcon)
            } else {
                let dot = UIView()
                dot.backgroundColor = isCurrent ? .white : UIColor.white.withAlphaComponent(0.42)
                dot.layer.cornerRadius = 3.5
                dot.widthAnchor.constraint(equalToConstant: 7).isActive = true
                dot.heightAnchor.constraint(equalToConstant: 7).isActive = true
                cityDotsStack.addArrangedSubview(dot)
            }
        }
    }

    // MARK: - 数据加载与渲染

    private func loadCachedAndRefresh() {
        if let preview = previewCity {
            currentCity = preview
            heroCityLabel.text = preview.name
            stickyCityLabel.text = preview.name
            if let cached = WeatherDataStore.shared.cachedSnapshot(for: preview.id) {
                render(snapshot: cached)
            }
            fetchLatestWeather()
            return
        }

        currentCity = WeatherDataStore.shared.activeCity()
        heroCityLabel.text = currentCity?.name ?? "正在定位"
        stickyCityLabel.text = currentCity?.name ?? "正在定位"
        rebuildCityDots()

        if let city = currentCity, let cached = WeatherDataStore.shared.cachedSnapshot(for: city.id) {
            render(snapshot: cached)
        }

        let authStatus = WeatherLocationManager.shared.authorizationStatus
        let hasGPSCity = WeatherDataStore.shared.savedCities().contains(where: { $0.isCurrentLocation })
        let canLocate = authStatus == .notDetermined || authStatus == .authorizedWhenInUse || authStatus == .authorizedAlways
        let needsLocation = currentCity == nil || (!hasAttemptedAutoLocation && canLocate && !hasGPSCity)

        if needsLocation {
            hasAttemptedAutoLocation = true
            WeatherLocationManager.shared.requestCurrentCity { [weak self] result in
                guard let self else { return }
                switch result {
                case let .success(gpsCity):
                    WeatherDataStore.shared.setActiveCity(gpsCity)
                    self.currentCity = gpsCity
                    self.heroCityLabel.text = gpsCity.name
                    self.stickyCityLabel.text = gpsCity.name
                    self.rebuildCityDots()
                    self.fetchLatestWeather()
                case .failure:
                    if self.currentCity != nil {
                        self.fetchLatestWeather()
                    } else {
                        self.heroCityLabel.text = "未选择城市"
                        self.heroFeelsLabel.text = "点击右下角列表选择城市"
                        self.adviceBodyLabel.text = "定位未开启，请点击右下角按钮搜索或选择城市。"
                    }
                }
            }
        } else {
            fetchLatestWeather()
        }
    }

    private func fetchLatestWeather() {
        guard let targetCity = currentCity else {
            refreshControl.endRefreshing()
            return
        }
        WeatherAPIService.shared.fetchWeather(for: targetCity) { [weak self] result in
            guard let self else { return }
            self.refreshControl.endRefreshing()
            guard self.currentCity?.id == targetCity.id else { return }

            switch result {
            case let .success(snapshot):
                self.render(snapshot: snapshot)
            case let .failure(error):
                if self.currentSnapshot == nil {
                    self.heroFeelsLabel.text = "获取天气失败，下拉重试"
                    self.adviceBodyLabel.text = error.localizedDescription
                }
            }
        }
    }

    private func render(snapshot: WeatherSnapshot) {
        currentSnapshot = snapshot
        heroCityLabel.text = snapshot.city.name
        stickyCityLabel.text = snapshot.city.name

        heroTempLabel.text = "\(snapshot.temperature)°"
        heroHighLowLabel.text = "最高 \(snapshot.highTemp)°  最低 \(snapshot.lowTemp)°"
        heroFeelsLabel.text = "体感温度：\(snapshot.apparentTemperature)° · \(snapshot.conditionText)"
        stickySummaryLabel.text = "\(snapshot.temperature)° | 体感温度：\(snapshot.apparentTemperature)°"

        if let alert = snapshot.alertSummary {
            alertCardView.isHidden = false
            alertTitleLabel.text = alert.headline
            alertDetailLabel.text = alert.detail
            alertSourceLabel.text = alert.source
        } else {
            alertCardView.isHidden = true
        }

        if let aqi = snapshot.aqi {
            aqiCardView.isHidden = false
            let level: String
            switch aqi {
            case ...50: level = "优"
            case 51 ... 100: level = "良"
            case 101 ... 150: level = "轻度污染"
            case 151 ... 200: level = "中度污染"
            default: level = "重度污染"
            }
            aqiTitleLabel.text = "\(aqi) - \(level)"
            aqiDescLabel.text = "当前空气质量指数（AQI）为 \(aqi)。"
            aqiRainbowBar.setAQI(aqi)
        } else {
            aqiCardView.isHidden = true
        }

        updateAtmosphere()
        renderHourly(snapshot)
        renderDaily(snapshot.daily, currentTemp: snapshot.temperature)
        updateAQIMap(for: snapshot)

        feelsCardValueLabel.text = "\(snapshot.apparentTemperature)°"
        if snapshot.apparentTemperature < snapshot.temperature - 1 {
            feelsCardSubLabel.text = "风使体感温度比实际气温低。"
        } else if snapshot.apparentTemperature > snapshot.temperature + 1 {
            feelsCardSubLabel.text = "湿度使体感温度比实际气温略高。"
        } else {
            feelsCardSubLabel.text = "与实际气温基本相近。"
        }

        avgTodayValueLabel.text = "最高 \(snapshot.highTemp)°"
        let weekAvgHigh: Int
        if !snapshot.daily.isEmpty {
            let sum = snapshot.daily.reduce(0) { $0 + $1.maxTemp }
            weekAvgHigh = Int(round(Double(sum) / Double(snapshot.daily.count)))
        } else {
            weekAvgHigh = snapshot.highTemp
        }
        avgWeekValueLabel.text = "最高 \(weekAvgHigh)°"

        if snapshot.todayPrecipitationMm <= 0 {
            precipValueLabel.text = "0 毫米"
        } else if snapshot.todayPrecipitationMm < 1 {
            precipValueLabel.text = "<1 毫米"
        } else {
            precipValueLabel.text = String(format: "%.1f 毫米", snapshot.todayPrecipitationMm)
        }
        if snapshot.tomorrowPrecipitationMm > 0 {
            precipSubLabel.text = String(format: "明天预计降水 %.1f 毫米。", snapshot.tomorrowPrecipitationMm)
        } else {
            precipSubLabel.text = "明天预计无明显降水。"
        }

        if let visMeters = snapshot.visibilityMeters {
            let km = max(1, Int(round(visMeters / 1000.0)))
            visibilityValueLabel.text = "\(km) 公里"
            visibilitySubLabel.text = km >= 10 ? "视野良好。" : (km >= 5 ? "视野一般。" : "能见度偏低，注意出行。")
        } else {
            visibilityValueLabel.text = "--"
            visibilitySubLabel.text = "暂无能见度数据"
        }

        humidityValueLabel.text = "\(snapshot.humidity)%"
        if let dew = snapshot.dewPoint {
            humiditySubLabel.text = "目前露点温度为 \(dew)°。"
        } else {
            humiditySubLabel.text = snapshot.humidity >= 75 ? "空气偏潮湿" : (snapshot.humidity <= 35 ? "空气偏干燥" : "体感舒适")
        }

        pressureGaugeView.setPressure(snapshot.surfacePressureHpa)

        windValueLabel.text = snapshot.windLevelText
        windSubLabel.text = "\(snapshot.windDirectionText) · \(Int(round(snapshot.windSpeedKmh))) km/h"

        uvValueLabel.text = snapshot.uvLevelText
        uvSubLabel.text = String(format: "指数 %.1f", snapshot.uvIndex)

        sunValueLabel.text = "\(snapshot.sunrise) / \(snapshot.sunset)"
        sunSubLabel.text = "今日日出与日落"

        adviceBodyLabel.text = snapshot.adviceText
        rebuildCityDots()
    }

    private func updateAtmosphere() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        let code = currentSnapshot?.weatherCode ?? 0
        let isDay = currentSnapshot?.isDay ?? true
        atmosphereView.update(weatherCode: code, isDay: isDay, isDark: isDark)
    }

    private func renderHourly(_ snapshot: WeatherSnapshot) {
        for view in hourlyStackView.arrangedSubviews {
            hourlyStackView.removeArrangedSubview(view)
            view.removeFromSuperview()
        }

        let sunriseHour = Int(snapshot.sunrise.prefix(2))
        let sunsetHour = Int(snapshot.sunset.prefix(2))
        var insertedSunrise = false
        var insertedSunset = false

        for item in snapshot.hourly {
            let vStack = makeHourlyColumn(item: item)
            hourlyStackView.addArrangedSubview(vStack)

            // 在气温模式下，于对应整点后插入日出 / 日落节点
            if hourlyMode == .temperature, item.timeText.hasSuffix("时"),
               let hourInt = Int(item.timeText.dropLast())
            {
                if !insertedSunrise, let sr = sunriseHour, hourInt == sr {
                    insertedSunrise = true
                    hourlyStackView.addArrangedSubview(makeSunEventColumn(time: snapshot.sunrise, label: "日出", symbol: "sunrise.fill"))
                } else if !insertedSunset, let ss = sunsetHour, hourInt == ss {
                    insertedSunset = true
                    hourlyStackView.addArrangedSubview(makeSunEventColumn(time: snapshot.sunset, label: "日落", symbol: "sunset.fill"))
                }
            }
        }
    }

    private func makeHourlyColumn(item: WeatherHourlyItem) -> UIStackView {
        let timeLbl = UILabel()
        timeLbl.text = item.timeText
        timeLbl.font = .systemFont(ofSize: 13, weight: item.timeText == "现在" ? .semibold : .medium)
        timeLbl.textColor = .white
        timeLbl.textAlignment = .center

        let iconView = UIImageView()
        iconView.contentMode = .scaleAspectFit
        let iconConfig = UIImage.SymbolConfiguration(pointSize: 20, weight: .medium)

        let middleLbl = UILabel()
        middleLbl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .semibold)
        middleLbl.textColor = UIColor(red: 0.45, green: 0.85, blue: 1.0, alpha: 1)
        middleLbl.textAlignment = .center

        let valueLbl = UILabel()
        valueLbl.font = .monospacedDigitSystemFont(ofSize: 15, weight: .semibold)
        valueLbl.textColor = .white
        valueLbl.textAlignment = .center

        switch hourlyMode {
        case .temperature:
            iconView.image = UIImage(
                systemName: WeatherCodeHelper.symbolName(for: item.weatherCode, isDay: item.isDay),
                withConfiguration: iconConfig
            )
            iconView.tintColor = .white
            middleLbl.text = item.precipitationProbability >= 15 ? "\(item.precipitationProbability)%" : " "
            valueLbl.text = "\(item.temperature)°"

        case .precipitation:
            let symbol = WeatherCodeHelper.isSnowy(item.weatherCode) ? "snowflake" : "drop.fill"
            iconView.image = UIImage(systemName: symbol, withConfiguration: iconConfig)
            iconView.tintColor = UIColor(red: 0.45, green: 0.85, blue: 1.0, alpha: 1)
            middleLbl.text = " "
            valueLbl.text = "\(item.precipitationProbability)%"

        case .wind:
            iconView.image = UIImage(systemName: "wind", withConfiguration: iconConfig)
            iconView.tintColor = UIColor.white.withAlphaComponent(0.9)
            middleLbl.text = "km/h"
            middleLbl.textColor = UIColor.white.withAlphaComponent(0.65)
            valueLbl.text = "\(Int(round(item.windSpeedKmh)))"
        }

        let vStack = UIStackView(arrangedSubviews: [timeLbl, iconView, middleLbl, valueLbl])
        vStack.axis = .vertical
        vStack.alignment = .center
        vStack.spacing = 4
        vStack.translatesAutoresizingMaskIntoConstraints = false
        vStack.widthAnchor.constraint(equalToConstant: 48).isActive = true
        iconView.heightAnchor.constraint(equalToConstant: 24).isActive = true
        return vStack
    }

    private func makeSunEventColumn(time: String, label: String, symbol: String) -> UIStackView {
        let timeLbl = UILabel()
        timeLbl.text = time
        timeLbl.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        timeLbl.textColor = .white
        timeLbl.textAlignment = .center

        let iconView = UIImageView(
            image: UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 20, weight: .medium))
        )
        iconView.tintColor = .systemYellow
        iconView.contentMode = .scaleAspectFit

        let spacer = UILabel()
        spacer.text = " "
        spacer.font = .systemFont(ofSize: 11)

        let eventLbl = UILabel()
        eventLbl.text = label
        eventLbl.font = .systemFont(ofSize: 15, weight: .semibold)
        eventLbl.textColor = .white
        eventLbl.textAlignment = .center

        let vStack = UIStackView(arrangedSubviews: [timeLbl, iconView, spacer, eventLbl])
        vStack.axis = .vertical
        vStack.alignment = .center
        vStack.spacing = 4
        vStack.translatesAutoresizingMaskIntoConstraints = false
        vStack.widthAnchor.constraint(equalToConstant: 52).isActive = true
        iconView.heightAnchor.constraint(equalToConstant: 24).isActive = true
        return vStack
    }

    private func renderDaily(_ items: [WeatherDailyItem], currentTemp: Int) {
        for view in dailyStackView.arrangedSubviews {
            dailyStackView.removeArrangedSubview(view)
            view.removeFromSuperview()
        }

        let weekMin = items.map(\.minTemp).min() ?? 0
        let weekMax = items.map(\.maxTemp).max() ?? 30
        let span = max(1, weekMax - weekMin)

        for (index, item) in items.enumerated() {
            let row = UIView()
            row.translatesAutoresizingMaskIntoConstraints = false

            let dayLbl = UILabel()
            dayLbl.text = item.dayLabel
            dayLbl.font = .systemFont(ofSize: 15, weight: .medium)
            dayLbl.textColor = .white
            dayLbl.translatesAutoresizingMaskIntoConstraints = false

            let iconStack = UIStackView()
            iconStack.axis = .vertical
            iconStack.alignment = .center
            iconStack.spacing = 1
            iconStack.translatesAutoresizingMaskIntoConstraints = false

            let iconView = UIImageView(
                image: UIImage(
                    systemName: WeatherCodeHelper.symbolName(for: item.weatherCode, isDay: true),
                    withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .medium)
                )
            )
            iconView.tintColor = .white
            iconView.contentMode = .scaleAspectFit
            iconView.heightAnchor.constraint(equalToConstant: 18).isActive = true
            iconStack.addArrangedSubview(iconView)

            if item.precipitationProbability >= 20 {
                let pLbl = UILabel()
                pLbl.text = "\(item.precipitationProbability)%"
                pLbl.font = .monospacedDigitSystemFont(ofSize: 10, weight: .semibold)
                pLbl.textColor = UIColor(red: 0.45, green: 0.85, blue: 1.0, alpha: 1)
                iconStack.addArrangedSubview(pLbl)
            }

            let minLbl = UILabel()
            minLbl.text = "\(item.minTemp)°"
            minLbl.font = .monospacedDigitSystemFont(ofSize: 14, weight: .medium)
            minLbl.textColor = UIColor.white.withAlphaComponent(0.68)
            minLbl.textAlignment = .right
            minLbl.translatesAutoresizingMaskIntoConstraints = false

            let currentDotFraction: CGFloat? = (index == 0)
                ? CGFloat(currentTemp - weekMin) / CGFloat(span)
                : nil

            let track = TemperatureRangeBarView(
                startFraction: CGFloat(item.minTemp - weekMin) / CGFloat(span),
                endFraction: CGFloat(item.maxTemp - weekMin) / CGFloat(span),
                currentDotFraction: currentDotFraction
            )
            track.translatesAutoresizingMaskIntoConstraints = false

            let maxLbl = UILabel()
            maxLbl.text = "\(item.maxTemp)°"
            maxLbl.font = .monospacedDigitSystemFont(ofSize: 14, weight: .semibold)
            maxLbl.textColor = .white
            maxLbl.textAlignment = .right
            maxLbl.translatesAutoresizingMaskIntoConstraints = false

            row.addSubview(dayLbl)
            row.addSubview(iconStack)
            row.addSubview(minLbl)
            row.addSubview(track)
            row.addSubview(maxLbl)

            NSLayoutConstraint.activate([
                row.heightAnchor.constraint(equalToConstant: 48),

                dayLbl.leadingAnchor.constraint(equalTo: row.leadingAnchor),
                dayLbl.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                dayLbl.widthAnchor.constraint(equalToConstant: 44),

                iconStack.leadingAnchor.constraint(equalTo: dayLbl.trailingAnchor, constant: 4),
                iconStack.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                iconStack.widthAnchor.constraint(equalToConstant: 36),

                minLbl.leadingAnchor.constraint(equalTo: iconStack.trailingAnchor, constant: 6),
                minLbl.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                minLbl.widthAnchor.constraint(equalToConstant: 34),

                maxLbl.trailingAnchor.constraint(equalTo: row.trailingAnchor),
                maxLbl.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                maxLbl.widthAnchor.constraint(equalToConstant: 34),

                track.leadingAnchor.constraint(equalTo: minLbl.trailingAnchor, constant: 10),
                track.trailingAnchor.constraint(equalTo: maxLbl.leadingAnchor, constant: -10),
                track.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                track.heightAnchor.constraint(equalToConstant: 6),
            ])

            dailyStackView.addArrangedSubview(row)

            if index < items.count - 1 {
                let sep = UIView()
                sep.backgroundColor = UIColor.white.withAlphaComponent(0.14)
                sep.heightAnchor.constraint(equalToConstant: 0.5).isActive = true
                dailyStackView.addArrangedSubview(sep)
            }
        }
    }

    private func makeGlassCardHeader(title: String, subtitle: String?) -> UIView {
        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false

        let titleLbl = UILabel()
        titleLbl.text = title
        titleLbl.font = .systemFont(ofSize: 13, weight: .semibold)
        titleLbl.textColor = UIColor.white.withAlphaComponent(0.85)
        titleLbl.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(titleLbl)

        NSLayoutConstraint.activate([
            titleLbl.topAnchor.constraint(equalTo: container.topAnchor),
            titleLbl.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            titleLbl.trailingAnchor.constraint(lessThanOrEqualTo: container.trailingAnchor),
        ])

        if let subtitle {
            let subLbl = UILabel()
            subLbl.text = subtitle
            subLbl.font = .systemFont(ofSize: 11)
            subLbl.textColor = UIColor.white.withAlphaComponent(0.65)
            subLbl.translatesAutoresizingMaskIntoConstraints = false
            container.addSubview(subLbl)
            NSLayoutConstraint.activate([
                subLbl.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 2),
                subLbl.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                subLbl.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            ])
        } else {
            titleLbl.bottomAnchor.constraint(equalTo: container.bottomAnchor).isActive = true
        }

        return container
    }

    // MARK: - 交互事件

    @objc private func backTapped() {
        navigationController?.popViewController(animated: true)
    }

    @objc private func manualRefreshTapped() {
        fetchLatestWeather()
    }

    @objc private func handleSwipeLeft() {
        switchSavedCity(delta: 1)
    }

    @objc private func handleSwipeRight() {
        switchSavedCity(delta: -1)
    }

    @objc private func cycleNextSavedCityTapped() {
        let cities = WeatherDataStore.shared.savedCities()
        guard cities.count > 1 else {
            openCityManagementTapped()
            return
        }
        switchSavedCity(delta: 1)
    }

    private func switchSavedCity(delta: Int) {
        let cities = WeatherDataStore.shared.savedCities()
        guard cities.count > 1 else { return }

        let currentIdx = cities.firstIndex(where: { $0.id == currentCity?.id }) ?? 0
        let nextIdx = (currentIdx + delta + cities.count) % cities.count
        let nextCity = cities[nextIdx]
        guard nextCity.id != currentCity?.id else { return }

        let transition = CATransition()
        transition.type = .push
        transition.subtype = delta > 0 ? .fromRight : .fromLeft
        transition.duration = 0.26
        transition.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        scrollView.layer.add(transition, forKey: "citySwitch")

        WeatherDataStore.shared.setActiveCity(nextCity)
        currentCity = nextCity
        currentSnapshot = WeatherDataStore.shared.cachedSnapshot(for: nextCity.id)
        scrollView.setContentOffset(CGPoint(x: 0, y: -scrollView.adjustedContentInset.top), animated: false)
        stickyHeaderView.alpha = 0
        heroHeaderView.alpha = 1
        rebuildCityDots()

        if let cached = currentSnapshot {
            render(snapshot: cached)
        } else {
            heroCityLabel.text = nextCity.name
            stickyCityLabel.text = nextCity.name
            heroTempLabel.text = "--°"
            heroFeelsLabel.text = "正在获取天气..."
        }
        fetchLatestWeather()
    }

    @objc private func openCityManagementTapped() {
        let cityVC = WeatherCityManagementViewController()
        cityVC.hidesBottomBarWhenPushed = true
        cityVC.onSelectCity = { [weak self] selectedCity in
            guard let self else { return }
            self.currentCity = selectedCity
            self.currentSnapshot = WeatherDataStore.shared.cachedSnapshot(for: selectedCity.id)
            self.rebuildCityDots()
            if let cached = self.currentSnapshot {
                self.render(snapshot: cached)
            } else {
                self.heroCityLabel.text = selectedCity.name
                self.stickyCityLabel.text = selectedCity.name
            }
            self.fetchLatestWeather()
        }
        navigationController?.pushViewController(cityVC, animated: true)
    }
}

// MARK: - MKMapViewDelegate（空气质量云状无缝覆盖与中心气泡）

extension WeatherViewController: MKMapViewDelegate {
    func mapView(_: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
        if let cloudOverlay = overlay as? AQICloudOverlay {
            return AQICloudOverlayRenderer(overlay: cloudOverlay)
        }
        return MKOverlayRenderer(overlay: overlay)
    }

    func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
        guard let aqiAnnotation = annotation as? AQIAnnotation else { return nil }
        let id = "AQIMapPin"
        let view = mapView.dequeueReusableAnnotationView(withIdentifier: id)
            ?? MKAnnotationView(annotation: annotation, reuseIdentifier: id)
        view.annotation = annotation
        view.image = Self.makeAQIPinImage(aqi: aqiAnnotation.aqi, cityName: aqiAnnotation.title ?? "")
        view.centerOffset = CGPoint(x: 0, y: 7)
        return view
    }

    fileprivate static func makeAQIPinImage(aqi: Int, cityName: String) -> UIImage {
        let circleSize: CGFloat = 34
        let labelHeight: CGFloat = 16
        let canvasWidth: CGFloat = max(84, CGFloat(cityName.count) * 14 + 16)
        let canvasHeight: CGFloat = circleSize + labelHeight + 10
        let size = CGSize(width: canvasWidth, height: canvasHeight)

        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            let circleOrigin = CGPoint(x: (canvasWidth - circleSize) / 2, y: 4)
            let circleRect = CGRect(origin: circleOrigin, size: CGSize(width: circleSize, height: circleSize))

            // 白色圆牌 + 柔和阴影（苹果天气同款）
            cg.saveGState()
            cg.setShadow(offset: CGSize(width: 0, height: 2), blur: 6, color: UIColor.black.withAlphaComponent(0.24).cgColor)
            UIColor.white.setFill()
            UIBezierPath(ovalIn: circleRect).fill()
            cg.restoreGState()

            // AQI 数值
            let aqiText = "\(aqi)" as NSString
            let aqiAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedDigitSystemFont(ofSize: 13, weight: .bold),
                .foregroundColor: UIColor(white: 0.12, alpha: 1),
            ]
            let aqiSize = aqiText.size(withAttributes: aqiAttrs)
            aqiText.draw(
                at: CGPoint(
                    x: circleRect.midX - aqiSize.width / 2,
                    y: circleRect.midY - aqiSize.height / 2
                ),
                withAttributes: aqiAttrs
            )

            // 底部城市名（带轻微白色描边，浅/深色底图上都清晰）
            if !cityName.isEmpty {
                let nameText = cityName as NSString
                let strokeAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 11, weight: .semibold),
                    .strokeColor: UIColor.white.withAlphaComponent(0.92),
                    .strokeWidth: -3.5,
                    .foregroundColor: UIColor(white: 0.12, alpha: 1),
                ]
                let nameSize = nameText.size(withAttributes: strokeAttrs)
                nameText.draw(
                    at: CGPoint(
                        x: (canvasWidth - nameSize.width) / 2,
                        y: circleRect.maxY + 3
                    ),
                    withAttributes: strokeAttrs
                )
            }
        }
    }
}

private final class AQIAnnotation: NSObject, MKAnnotation {
    let coordinate: CLLocationCoordinate2D
    let aqi: Int
    let title: String?

    init(coordinate: CLLocationCoordinate2D, aqi: Int, cityName: String) {
        self.coordinate = coordinate
        self.aqi = aqi
        title = cityName
        super.init()
    }
}

/// 空气质量云状无缝覆盖层（多个监测区域圆盘在单一透明度图层融合，无重叠接缝）
private final class AQICloudOverlay: NSObject, MKOverlay {
    struct StationBlob {
        let coordinate: CLLocationCoordinate2D
        let radiusMeters: CLLocationDistance
    }

    let coordinate: CLLocationCoordinate2D
    let boundingMapRect: MKMapRect
    let blobs: [StationBlob]
    let tintColor: UIColor

    init(center: CLLocationCoordinate2D, blobs: [StationBlob], tintColor: UIColor) {
        coordinate = center
        self.blobs = blobs
        self.tintColor = tintColor

        var unionRect = MKMapRect.null
        for blob in blobs {
            let mapPoint = MKMapPoint(blob.coordinate)
            let pointsPerMeter = MKMapPointsPerMeterAtLatitude(blob.coordinate.latitude)
            let radiusPoints = blob.radiusMeters * pointsPerMeter
            let rect = MKMapRect(
                x: mapPoint.x - radiusPoints,
                y: mapPoint.y - radiusPoints,
                width: radiusPoints * 2,
                height: radiusPoints * 2
            )
            unionRect = unionRect.isNull ? rect : unionRect.union(rect)
        }
        boundingMapRect = unionRect
        super.init()
    }

    static func makeMetropolitanCloud(center: CLLocationCoordinate2D, tintColor: UIColor) -> AQICloudOverlay {
        // 围绕主城区及周边区县的自然云朵状监测站分布（顶部与边角留白，呈现有机波浪轮廓）
        let specs: [(Double, Double, CLLocationDistance)] = [
            (0.00, 0.00, 12500),
            (0.11, -0.02, 10500),
            (0.08, 0.06, 9800),
            (0.06, -0.11, 9600),
            (-0.02, 0.11, 10800),
            (-0.04, -0.14, 10200),
            (-0.10, 0.03, 11800),
            (-0.11, -0.08, 10800),
            (-0.12, 0.14, 9200),
            (-0.18, 0.01, 10000),
            (-0.17, -0.12, 9500),
            (0.02, 0.04, 9000),
        ]
        let blobs = specs.map { dLat, dLon, radius in
            StationBlob(
                coordinate: CLLocationCoordinate2D(latitude: center.latitude + dLat, longitude: center.longitude + dLon),
                radiusMeters: radius
            )
        }
        return AQICloudOverlay(center: center, blobs: blobs, tintColor: tintColor)
    }
}

private final class AQICloudOverlayRenderer: MKOverlayRenderer {
    private let cloudOverlay: AQICloudOverlay

    init(overlay: AQICloudOverlay) {
        cloudOverlay = overlay
        super.init(overlay: overlay)
    }

    override func draw(_ mapRect: MKMapRect, zoomScale _: MKZoomScale, in context: CGContext) {
        context.saveGState()
        // 单一透明度图层：内部所有圆盘以 100% 不透明融合为一个无缝形状，再整体以 0.66 透明度叠加
        context.setAlpha(0.66)
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        context.setFillColor(cloudOverlay.tintColor.cgColor)

        for blob in cloudOverlay.blobs {
            let centerMapPoint = MKMapPoint(blob.coordinate)
            let pointsPerMeter = MKMapPointsPerMeterAtLatitude(blob.coordinate.latitude)
            let radiusMapPoints = blob.radiusMeters * pointsPerMeter

            let blobMapRect = MKMapRect(
                x: centerMapPoint.x - radiusMapPoints,
                y: centerMapPoint.y - radiusMapPoints,
                width: radiusMapPoints * 2,
                height: radiusMapPoints * 2
            )
            guard blobMapRect.intersects(mapRect) else { continue }

            context.fillEllipse(in: rect(for: blobMapRect))
        }

        context.endTransparencyLayer()
        context.restoreGState()
    }
}

// MARK: - 全屏交互式空气质量地图页

private final class AQIFullScreenMapViewController: UIViewController, MKMapViewDelegate {
    private let snapshot: WeatherSnapshot
    private let mapView = MKMapView()

    init(snapshot: WeatherSnapshot) {
        self.snapshot = snapshot
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground

        mapView.mapType = .mutedStandard
        mapView.pointOfInterestFilter = .excludingAll
        mapView.showsBuildings = false
        mapView.delegate = self
        mapView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(mapView)

        let closeButton = UIButton(type: .system)
        closeButton.setImage(
            UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .bold)),
            for: .normal
        )
        closeButton.tintColor = .label
        closeButton.backgroundColor = UIColor.secondarySystemBackground.withAlphaComponent(0.92)
        closeButton.layer.cornerRadius = 18
        closeButton.layer.shadowColor = UIColor.black.cgColor
        closeButton.layer.shadowOpacity = 0.14
        closeButton.layer.shadowRadius = 8
        closeButton.layer.shadowOffset = CGSize(width: 0, height: 2)
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        closeButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        view.addSubview(closeButton)

        // 底部空气质量图例卡片
        let legendCard = UIVisualEffectView(effect: UIBlurEffect(style: .systemChromeMaterial))
        legendCard.layer.cornerRadius = 16
        legendCard.clipsToBounds = true
        legendCard.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(legendCard)

        let aqi = snapshot.aqi ?? 30
        let aqiLevel: String
        switch aqi {
        case ...50: aqiLevel = "优"
        case 51 ... 100: aqiLevel = "良"
        case 101 ... 150: aqiLevel = "轻度污染"
        case 151 ... 200: aqiLevel = "中度污染"
        default: aqiLevel = "重度污染"
        }
        let legendTitle = UILabel()
        legendTitle.text = "\(snapshot.city.name) · 空气质量 \(aqi)（\(aqiLevel)）"
        legendTitle.font = .systemFont(ofSize: 14, weight: .semibold)
        legendTitle.textColor = .label
        legendTitle.translatesAutoresizingMaskIntoConstraints = false

        let rainbowBar = AQIRainbowBarView()
        rainbowBar.setAQI(aqi)
        rainbowBar.translatesAutoresizingMaskIntoConstraints = false

        let scaleStack = UIStackView()
        scaleStack.axis = .horizontal
        scaleStack.distribution = .equalSpacing
        scaleStack.translatesAutoresizingMaskIntoConstraints = false
        for labelText in ["0 优", "50 良", "100 轻度", "150 中度", "200+ 重度"] {
            let lbl = UILabel()
            lbl.text = labelText
            lbl.font = .systemFont(ofSize: 10, weight: .medium)
            lbl.textColor = .secondaryLabel
            scaleStack.addArrangedSubview(lbl)
        }

        legendCard.contentView.addSubview(legendTitle)
        legendCard.contentView.addSubview(rainbowBar)
        legendCard.contentView.addSubview(scaleStack)

        NSLayoutConstraint.activate([
            mapView.topAnchor.constraint(equalTo: view.topAnchor),
            mapView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            mapView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            mapView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            closeButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
            closeButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            closeButton.widthAnchor.constraint(equalToConstant: 36),
            closeButton.heightAnchor.constraint(equalToConstant: 36),

            legendCard.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            legendCard.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            legendCard.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12),

            legendTitle.topAnchor.constraint(equalTo: legendCard.contentView.topAnchor, constant: 12),
            legendTitle.leadingAnchor.constraint(equalTo: legendCard.contentView.leadingAnchor, constant: 16),
            legendTitle.trailingAnchor.constraint(equalTo: legendCard.contentView.trailingAnchor, constant: -16),

            rainbowBar.topAnchor.constraint(equalTo: legendTitle.bottomAnchor, constant: 10),
            rainbowBar.leadingAnchor.constraint(equalTo: legendCard.contentView.leadingAnchor, constant: 16),
            rainbowBar.trailingAnchor.constraint(equalTo: legendCard.contentView.trailingAnchor, constant: -16),
            rainbowBar.heightAnchor.constraint(equalToConstant: 8),

            scaleStack.topAnchor.constraint(equalTo: rainbowBar.bottomAnchor, constant: 6),
            scaleStack.leadingAnchor.constraint(equalTo: legendCard.contentView.leadingAnchor, constant: 16),
            scaleStack.trailingAnchor.constraint(equalTo: legendCard.contentView.trailingAnchor, constant: -16),
            scaleStack.bottomAnchor.constraint(equalTo: legendCard.contentView.bottomAnchor, constant: -12),
        ])

        let coord = CLLocationCoordinate2D(latitude: snapshot.city.latitude, longitude: snapshot.city.longitude)
        mapView.setRegion(
            MKCoordinateRegion(center: coord, span: MKCoordinateSpan(latitudeDelta: 0.45, longitudeDelta: 0.45)),
            animated: false
        )
        let color = WeatherViewController.aqiMapColor(for: aqi)
        let cloud = AQICloudOverlay.makeMetropolitanCloud(center: coord, tintColor: color)
        mapView.addOverlay(cloud, level: .aboveRoads)
        mapView.addAnnotation(AQIAnnotation(coordinate: coord, aqi: aqi, cityName: snapshot.city.name))
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
    }

    func mapView(_: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
        if let cloudOverlay = overlay as? AQICloudOverlay {
            return AQICloudOverlayRenderer(overlay: cloudOverlay)
        }
        return MKOverlayRenderer(overlay: overlay)
    }

    func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
        guard let aqiAnnotation = annotation as? AQIAnnotation else { return nil }
        let id = "AQIFullMapPin"
        let view = mapView.dequeueReusableAnnotationView(withIdentifier: id)
            ?? MKAnnotationView(annotation: annotation, reuseIdentifier: id)
        view.annotation = annotation
        view.image = WeatherViewController.makeAQIPinImage(aqi: aqiAnnotation.aqi, cityName: aqiAnnotation.title ?? "")
        view.centerOffset = CGPoint(x: 0, y: 7)
        return view
    }
}

// MARK: - UIGestureRecognizerDelegate（避开 24h 横向滚动区与左边缘返回）

extension WeatherViewController: UIGestureRecognizerDelegate {
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        // 避开 24 小时预报横向滚动区域
        let pointInHourly = touch.location(in: hourlyScrollView)
        if hourlyScrollView.bounds.contains(pointInHourly) {
            return false
        }

        // 右滑时避开左边缘 28pt，保留系统边缘侧滑返回手势
        if let swipe = gestureRecognizer as? UISwipeGestureRecognizer, swipe.direction == .right {
            let pointInView = touch.location(in: view)
            if pointInView.x < 28 {
                return false
            }
        }
        return true
    }

    func gestureRecognizer(
        _: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        otherGestureRecognizer === scrollView.panGestureRecognizer
    }
}

// MARK: - UIScrollViewDelegate（滚动平滑吸顶）

extension WeatherViewController: UIScrollViewDelegate {
    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        let offsetY = scrollView.contentOffset.y + scrollView.adjustedContentInset.top
        let progress = min(max((offsetY - 55) / 70.0, 0), 1)
        stickyHeaderView.alpha = progress
        heroHeaderView.alpha = max(0, 1 - progress * 1.25)
    }
}

// MARK: - 毛玻璃卡片容器

private final class WeatherGlassCardView: UIView {
    let contentView = UIView()
    private let blurView = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterialDark))

    init(cornerRadius: CGFloat = 16) {
        super.init(frame: .zero)
        layer.cornerRadius = cornerRadius
        layer.borderWidth = 0.5
        layer.borderColor = UIColor.white.withAlphaComponent(0.18).cgColor
        clipsToBounds = true

        blurView.alpha = 0.72
        blurView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(blurView)

        contentView.backgroundColor = UIColor.black.withAlphaComponent(0.12)
        contentView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(contentView)

        NSLayoutConstraint.activate([
            blurView.topAnchor.constraint(equalTo: topAnchor),
            blurView.leadingAnchor.constraint(equalTo: leadingAnchor),
            blurView.trailingAnchor.constraint(equalTo: trailingAnchor),
            blurView.bottomAnchor.constraint(equalTo: bottomAnchor),

            contentView.topAnchor.constraint(equalTo: topAnchor),
            contentView.leadingAnchor.constraint(equalTo: leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

// MARK: - 底部圆形毛玻璃按钮

private final class WeatherGlassCircleButton: UIButton {
    private let blurView = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterialDark))

    init(symbolName: String, accessibility: String) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        layer.cornerRadius = 22
        layer.borderWidth = 0.5
        layer.borderColor = UIColor.white.withAlphaComponent(0.22).cgColor
        clipsToBounds = true
        accessibilityLabel = accessibility

        blurView.isUserInteractionEnabled = false
        blurView.alpha = 0.78
        blurView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(blurView)
        NSLayoutConstraint.activate([
            blurView.topAnchor.constraint(equalTo: topAnchor),
            blurView.leadingAnchor.constraint(equalTo: leadingAnchor),
            blurView.trailingAnchor.constraint(equalTo: trailingAnchor),
            blurView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])

        let config = UIImage.SymbolConfiguration(pointSize: 16, weight: .medium)
        setImage(UIImage(systemName: symbolName, withConfiguration: config), for: .normal)
        tintColor = .white
        if let imageView {
            bringSubviewToFront(imageView)
        }
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = min(bounds.width, bounds.height) / 2
        sendSubviewToBack(blurView)
    }
}

// MARK: - AQI 彩虹进度条（截图 1 同款）

private final class AQIRainbowBarView: UIView {
    private let gradientLayer = CAGradientLayer()
    private let indicatorDot = UIView()
    private var fraction: CGFloat = 0.08

    override init(frame: CGRect) {
        super.init(frame: frame)
        layer.cornerRadius = 4
        clipsToBounds = false

        gradientLayer.colors = [
            UIColor.systemGreen.cgColor,
            UIColor.systemYellow.cgColor,
            UIColor.systemOrange.cgColor,
            UIColor.systemRed.cgColor,
            UIColor.systemPurple.cgColor,
        ]
        gradientLayer.startPoint = CGPoint(x: 0, y: 0.5)
        gradientLayer.endPoint = CGPoint(x: 1, y: 0.5)
        gradientLayer.cornerRadius = 4
        layer.addSublayer(gradientLayer)

        indicatorDot.backgroundColor = .white
        indicatorDot.layer.cornerRadius = 4.5
        indicatorDot.layer.borderWidth = 1.5
        indicatorDot.layer.borderColor = UIColor.black.withAlphaComponent(0.28).cgColor
        addSubview(indicatorDot)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setAQI(_ aqi: Int) {
        fraction = min(max(CGFloat(aqi) / 300.0, 0.02), 0.98)
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        gradientLayer.frame = CGRect(x: 0, y: 1.5, width: bounds.width, height: 5)
        let dotSize: CGFloat = 9
        let x = bounds.width * fraction - dotSize / 2
        indicatorDot.frame = CGRect(
            x: min(max(x, 0), bounds.width - dotSize),
            y: (bounds.height - dotSize) / 2,
            width: dotSize,
            height: dotSize
        )
    }
}

// MARK: - 7 天预报温差进度条（支持今日当前温度小白点）

private final class TemperatureRangeBarView: UIView {
    private let startFraction: CGFloat
    private let endFraction: CGFloat
    private let currentDotFraction: CGFloat?
    private let fillLayer = CAGradientLayer()
    private let currentDot = UIView()

    init(startFraction: CGFloat, endFraction: CGFloat, currentDotFraction: CGFloat? = nil) {
        self.startFraction = min(max(startFraction, 0), 1)
        self.endFraction = min(max(endFraction, self.startFraction), 1)
        self.currentDotFraction = currentDotFraction.map { min(max($0, 0), 1) }
        super.init(frame: .zero)

        backgroundColor = UIColor.black.withAlphaComponent(0.22)
        layer.cornerRadius = 3
        clipsToBounds = false

        fillLayer.colors = [
            UIColor(red: 0.35, green: 0.80, blue: 0.96, alpha: 1).cgColor,
            UIColor(red: 0.96, green: 0.76, blue: 0.28, alpha: 1).cgColor,
        ]
        fillLayer.startPoint = CGPoint(x: 0, y: 0.5)
        fillLayer.endPoint = CGPoint(x: 1, y: 0.5)
        fillLayer.cornerRadius = 3
        layer.addSublayer(fillLayer)

        if self.currentDotFraction != nil {
            currentDot.backgroundColor = .white
            currentDot.layer.cornerRadius = 4
            currentDot.layer.borderWidth = 1
            currentDot.layer.borderColor = UIColor.black.withAlphaComponent(0.25).cgColor
            addSubview(currentDot)
        }
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let width = bounds.width
        let x = width * startFraction
        let w = max(14, width * (endFraction - startFraction))
        let clampedX = min(x, max(0, width - w))
        fillLayer.frame = CGRect(x: clampedX, y: 0, width: min(w, width), height: bounds.height)

        if let dotFraction = currentDotFraction {
            let dotSize: CGFloat = 8
            let dotX = min(max(width * dotFraction - dotSize / 2, clampedX), clampedX + w - dotSize)
            currentDot.frame = CGRect(x: dotX, y: (bounds.height - dotSize) / 2, width: dotSize, height: dotSize)
        }
    }
}

// MARK: - 气压环形刻度仪表盘（截图同款）

private final class PressureGaugeView: UIView {
    private let trackLayer = CAShapeLayer()
    private let indicatorLayer = CAShapeLayer()
    private let valueLabel = UILabel()
    private let unitLabel = UILabel()
    private let lowLabel = UILabel()
    private let highLabel = UILabel()

    private var pressureHpa: Int?

    override init(frame: CGRect) {
        super.init(frame: frame)

        trackLayer.fillColor = UIColor.clear.cgColor
        trackLayer.strokeColor = UIColor.white.withAlphaComponent(0.28).cgColor
        trackLayer.lineWidth = 7
        trackLayer.lineDashPattern = [2, 3.5]
        layer.addSublayer(trackLayer)

        indicatorLayer.fillColor = UIColor.clear.cgColor
        indicatorLayer.strokeColor = UIColor.white.cgColor
        indicatorLayer.lineWidth = 9
        indicatorLayer.lineCap = .round
        layer.addSublayer(indicatorLayer)

        valueLabel.text = "--"
        valueLabel.font = .monospacedDigitSystemFont(ofSize: 17, weight: .bold)
        valueLabel.textColor = .white
        valueLabel.textAlignment = .center
        valueLabel.translatesAutoresizingMaskIntoConstraints = false

        unitLabel.text = "百帕"
        unitLabel.font = .systemFont(ofSize: 11)
        unitLabel.textColor = UIColor.white.withAlphaComponent(0.75)
        unitLabel.textAlignment = .center
        unitLabel.translatesAutoresizingMaskIntoConstraints = false

        lowLabel.text = "低"
        lowLabel.font = .systemFont(ofSize: 11)
        lowLabel.textColor = UIColor.white.withAlphaComponent(0.75)
        lowLabel.translatesAutoresizingMaskIntoConstraints = false

        highLabel.text = "高"
        highLabel.font = .systemFont(ofSize: 11)
        highLabel.textColor = UIColor.white.withAlphaComponent(0.75)
        highLabel.translatesAutoresizingMaskIntoConstraints = false

        addSubview(valueLabel)
        addSubview(unitLabel)
        addSubview(lowLabel)
        addSubview(highLabel)

        NSLayoutConstraint.activate([
            valueLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            valueLabel.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -4),

            unitLabel.topAnchor.constraint(equalTo: valueLabel.bottomAnchor, constant: 1),
            unitLabel.centerXAnchor.constraint(equalTo: centerXAnchor),

            lowLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 18),
            lowLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2),

            highLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -18),
            highLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2),
        ])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setPressure(_ hpa: Int?) {
        pressureHpa = hpa
        if let hpa {
            let formatter = NumberFormatter()
            formatter.numberStyle = .decimal
            valueLabel.text = formatter.string(from: NSNumber(value: hpa)) ?? "\(hpa)"
        } else {
            valueLabel.text = "--"
        }
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let center = CGPoint(x: bounds.midX, y: bounds.midY + 2)
        let radius = min(bounds.width, bounds.height) * 0.43
        let startAngle = CGFloat.pi * 0.75
        let endAngle = CGFloat.pi * 2.25

        let trackPath = UIBezierPath(
            arcCenter: center,
            radius: radius,
            startAngle: startAngle,
            endAngle: endAngle,
            clockwise: true
        )
        trackLayer.path = trackPath.cgPath

        let value = Double(pressureHpa ?? 1013)
        let fraction = min(max((value - 970.0) / 80.0, 0.03), 0.97)
        let angle = startAngle + (endAngle - startAngle) * CGFloat(fraction)
        let tickPath = UIBezierPath(
            arcCenter: center,
            radius: radius,
            startAngle: angle - 0.03,
            endAngle: angle + 0.03,
            clockwise: true
        )
        indicatorLayer.path = tickPath.cgPath
    }
}
