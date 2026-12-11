//
//  StorageManagementViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/9.
//

import UIKit

/// 存储空间管理页面
final class StorageManagementViewController: UIViewController {
    // MARK: - 控件

    /// 页面滚动视图
    private let scrollView = UIScrollView()

    /// 页面内容容器
    private let contentView = UIView()

    /// 顶部空间统计容器
    private let storageInfoView = UIView()

    /// 当前占用空间标题
    private let storageTitleLabel: UILabel = {
        let label = UILabel()
        label.text = "当前占用空间"
        label.font = .systemFont(ofSize: 16, weight: .medium)
        label.textColor = .label
        label.numberOfLines = 1
        return label
    }()

    /// 手机存储空间占用比例说明
    private let storageDescriptionLabel: UILabel = {
        let label = UILabel()
        label.text = "占据手机2%存储空间"
        label.font = .systemFont(ofSize: 12)
        label.textColor = .secondaryLabel
        label.numberOfLines = 1
        return label
    }()

    /// 当前占用空间数值
    private let storageValueLabel: UILabel = {
        let label = UILabel()
        label.text = "计算中..."
        label.font = .systemFont(ofSize: 24, weight: .semibold)
        label.textColor = .label
        label.textAlignment = .right
        label.numberOfLines = 1
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.7
        return label
    }()

    /// 横向存储空间柱状图容器
    private let storageChartView = UIView()

    /// 柱状图三个颜色区域
    private let chartStackView: UIStackView = {
        let stackView = UIStackView()
        stackView.axis = .horizontal
        stackView.spacing = 0
        stackView.distribution = .fill
        stackView.layer.cornerRadius = 6
        stackView.clipsToBounds = true
        return stackView
    }()

    /// 本机占用颜色区域
    private let localStorageView = UIView()

    /// 手机已使用颜色区域
    private let usedStorageView = UIView()

    /// 手机可使用颜色区域
    private let availableStorageView = UIView()

    /// 三个图例容器
    private let legendStackView: UIStackView = {
        let stackView = UIStackView()
        stackView.axis = .horizontal
        stackView.distribution = .equalSpacing
        stackView.alignment = .center
        return stackView
    }()

    /// 三张存储空间卡片容器
    private let storageCardsStackView: UIStackView = {
        let stackView = UIStackView()
        stackView.axis = .vertical
        stackView.spacing = 12
        stackView.alignment = .fill
        stackView.distribution = .fill
        return stackView
    }()

    /// 缓存大小
    private let cacheSizeLabel = UILabel()

    /// 通知消息大小
    private let notificationSizeLabel = UILabel()

    /// 必要文件大小
    private let requiredSizeLabel = UILabel()

    // MARK: - 颜色

    /// 图表蓝色
    private let localStorageColor = UIColor.systemBlue

    /// 图表橘色
    private let usedStorageColor = UIColor(
        red: 243 / 255.0,
        green: 153 / 255.0,
        blue: 65 / 255.0,
        alpha: 1
    )

    /// 图表白色
    private let availableStorageColor = UIColor.white

    /// 缓存清理按钮
    private let cacheClearButton = UIButton(type: .system)

    /// 通知消息清理按钮
    private let notificationClearButton = UIButton(type: .system)

    // MARK: - 存储目录

    /// 缓存目录
    private var cacheDirectories: [URL] {
        var directories: [URL] = []

        if let cacheURL = FileManager.default.urls(
            for: .cachesDirectory,
            in: .userDomainMask
        ).first {
            directories.append(cacheURL)
        }

        let temporaryURL = URL(
            fileURLWithPath: NSTemporaryDirectory(),
            isDirectory: true
        )

        directories.append(temporaryURL)

        return directories
    }

    /// 通知消息目录
    ///
    /// 当前按照 Documents/NotificationMessages 作为消息保存目录
    private var notificationDirectory: URL? {
        guard let documentsURL = FileManager.default.urls(
            for: .documentDirectory,
            in: .userDomainMask
        ).first else {
            return nil
        }

        return documentsURL.appendingPathComponent(
            "NotificationMessages",
            isDirectory: true
        )
    }

    /// 必要文件目录
    private var requiredDirectories: [URL] {
        var directories: [URL] = [
            Bundle.main.bundleURL,
        ]

        if let supportURL = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first {
            directories.append(supportURL)
        }

        return directories
    }

    // MARK: - 存储数据

    /// 当前统计数据
    private struct StorageStats {
        var appSize: Int64 = 0
        var cacheSize: Int64 = 0
        var notificationSize: Int64 = 0
        var requiredSize: Int64 = 0
        var totalSize: Int64 = 0
        var freeSize: Int64 = 0
    }

    /// 当前存储数据
    private var storageStats = StorageStats()

    /// 图表宽度约束
    private var chartWidthConstraints: [NSLayoutConstraint] = []

    /// 上一次图表宽度
    private var lastChartWidth: CGFloat = 0

    /// 图表是否需要刷新
    private var chartNeedsUpdate = true

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()

        setupView()
        setupNavigationBar()
        setupStorageInfoView()
        setupStorageChartView()
        setupStorageCardsView()
        setupLayout()

        calculateAllStorage()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()

        let currentWidth = chartStackView.bounds.width

        if chartNeedsUpdate ||
            abs(currentWidth - lastChartWidth) > 0.5
        {
            updateChartWidths()
        }
    }

    // MARK: - 页面初始化

    /// 初始化页面背景
    private func setupView() {
        view.backgroundColor = SettingsStyle.pageBackgroundColor
    }

    /// 设置导航栏
    private func setupNavigationBar() {
        setupCustomNavigationBar(title: "存储空间管理")
    }

    // MARK: - 顶部空间统计

    /// 创建顶部空间统计区域
    private func setupStorageInfoView() {
        storageInfoView.backgroundColor = .clear

        storageInfoView.addSubview(storageTitleLabel)
        storageInfoView.addSubview(storageDescriptionLabel)
        storageInfoView.addSubview(storageValueLabel)

        storageTitleLabel.translatesAutoresizingMaskIntoConstraints = false
        storageDescriptionLabel.translatesAutoresizingMaskIntoConstraints = false
        storageValueLabel.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            storageTitleLabel.leadingAnchor.constraint(
                equalTo: storageInfoView.leadingAnchor
            ),

            storageTitleLabel.topAnchor.constraint(
                equalTo: storageInfoView.topAnchor,
                constant: 4
            ),

            storageDescriptionLabel.leadingAnchor.constraint(
                equalTo: storageTitleLabel.leadingAnchor
            ),

            storageDescriptionLabel.topAnchor.constraint(
                equalTo: storageTitleLabel.bottomAnchor,
                constant: 8
            ),

            storageDescriptionLabel.bottomAnchor.constraint(
                equalTo: storageInfoView.bottomAnchor,
                constant: -4
            ),

            storageValueLabel.leadingAnchor.constraint(
                greaterThanOrEqualTo: storageTitleLabel.trailingAnchor,
                constant: 12
            ),

            storageValueLabel.trailingAnchor.constraint(
                equalTo: storageInfoView.trailingAnchor
            ),

            storageValueLabel.centerYAnchor.constraint(
                equalTo: storageInfoView.centerYAnchor
            ),

            storageTitleLabel.trailingAnchor.constraint(
                lessThanOrEqualTo: storageValueLabel.leadingAnchor,
                constant: -12
            ),

            storageDescriptionLabel.trailingAnchor.constraint(
                lessThanOrEqualTo: storageValueLabel.leadingAnchor,
                constant: -12
            ),
        ])
    }

    // MARK: - 存储空间柱状图

    /// 创建柱状图下方的颜色图例
    private func createLegend(
        color: UIColor,
        title: String
    ) -> UIStackView {
        let colorView = UIView()
        colorView.backgroundColor = color
        colorView.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            colorView.widthAnchor.constraint(equalToConstant: 10),
            colorView.heightAnchor.constraint(equalToConstant: 10),
        ])

        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = .systemFont(ofSize: 12)
        titleLabel.textColor = .label
        titleLabel.numberOfLines = 1
        titleLabel.lineBreakMode = .byClipping

        let stackView = UIStackView(
            arrangedSubviews: [
                colorView,
                titleLabel,
            ]
        )

        stackView.axis = .horizontal
        stackView.alignment = .center
        stackView.spacing = 5
        stackView.distribution = .fill

        return stackView
    }

    /// 创建存储空间柱状图和图例
    private func setupStorageChartView() {
        localStorageView.backgroundColor = localStorageColor
        usedStorageView.backgroundColor = usedStorageColor
        availableStorageView.backgroundColor = availableStorageColor

        availableStorageView.layer.borderWidth = 0.5
        availableStorageView.layer.borderColor = UIColor.separator.cgColor

        chartStackView.addArrangedSubview(localStorageView)
        chartStackView.addArrangedSubview(usedStorageView)
        chartStackView.addArrangedSubview(availableStorageView)

        legendStackView.addArrangedSubview(
            createLegend(
                color: localStorageColor,
                title: "本机占用"
            )
        )

        legendStackView.addArrangedSubview(
            createLegend(
                color: usedStorageColor,
                title: "手机已使用"
            )
        )

        legendStackView.addArrangedSubview(
            createLegend(
                color: availableStorageColor,
                title: "手机可使用"
            )
        )

        storageChartView.addSubview(chartStackView)
        storageChartView.addSubview(legendStackView)

        chartStackView.translatesAutoresizingMaskIntoConstraints = false
        legendStackView.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            chartStackView.topAnchor.constraint(
                equalTo: storageChartView.topAnchor
            ),

            chartStackView.leadingAnchor.constraint(
                equalTo: storageChartView.leadingAnchor
            ),

            chartStackView.trailingAnchor.constraint(
                equalTo: storageChartView.trailingAnchor
            ),

            chartStackView.heightAnchor.constraint(
                equalToConstant: 12
            ),

            legendStackView.topAnchor.constraint(
                equalTo: chartStackView.bottomAnchor,
                constant: 14
            ),

            legendStackView.leadingAnchor.constraint(
                equalTo: storageChartView.leadingAnchor
            ),

            legendStackView.trailingAnchor.constraint(
                equalTo: storageChartView.trailingAnchor
            ),

            legendStackView.bottomAnchor.constraint(
                equalTo: storageChartView.bottomAnchor
            ),
        ])
    }

    /// 根据实际存储数据更新柱状图宽度
    private func updateChartWidths() {
        let chartWidth = chartStackView.bounds.width

        guard chartWidth > 0 else {
            return
        }

        for chartWidthConstraint in chartWidthConstraints {
            chartWidthConstraint.isActive = false
        }

        chartWidthConstraints.removeAll()

        let totalSize = max(0, storageStats.totalSize)
        let freeSize = max(0, storageStats.freeSize)
        let appSize = max(0, storageStats.appSize)

        let localRatio: CGFloat
        let usedRatio: CGFloat
        let availableRatio: CGFloat

        if totalSize > 0 {
            localRatio = CGFloat(appSize) / CGFloat(totalSize)
            usedRatio = CGFloat(
                max(0, totalSize - freeSize)
            ) / CGFloat(totalSize)
            availableRatio = CGFloat(freeSize) / CGFloat(totalSize)
        } else {
            localRatio = 0.02
            usedRatio = 0.58
            availableRatio = 0.40
        }

        // 本机占用至少保留少量显示宽度
        var localWidth = max(
            3,
            chartWidth * min(localRatio, 1)
        )

        localWidth = min(localWidth, chartWidth)

        // 手机已使用部分不包含本机占用部分
        var usedWidth = max(
            0,
            chartWidth * usedRatio - localWidth
        )

        if localWidth + usedWidth > chartWidth {
            usedWidth = max(0, chartWidth - localWidth)
        }

        let availableWidth = max(
            0,
            chartWidth - localWidth - usedWidth
        )

        chartWidthConstraints = [
            localStorageView.widthAnchor.constraint(
                equalToConstant: localWidth
            ),

            usedStorageView.widthAnchor.constraint(
                equalToConstant: usedWidth
            ),

            availableStorageView.widthAnchor.constraint(
                equalToConstant: availableWidth
            ),
        ]

        NSLayoutConstraint.activate(chartWidthConstraints)

        lastChartWidth = chartWidth
        chartNeedsUpdate = false
    }

    // MARK: - 存储空间卡片

    /// 创建三张存储空间卡片
    private func setupStorageCardsView() {
        storageCardsStackView.axis = .vertical
        storageCardsStackView.spacing = 12
        storageCardsStackView.alignment = .fill
        storageCardsStackView.distribution = .fill

        // 缓存卡片
        storageCardsStackView.addArrangedSubview(
            createStorageCard(
                title: "缓存",
                sizeLabel: cacheSizeLabel,
                description: "缓存是使用过程中产生的临时数据, 清理不会影响正常使用",
                clearButton: cacheClearButton,
                clearAction: { [weak self] in
                    self?.clearCache()
                }
            )
        )

        // 通知消息卡片
        storageCardsStackView.addArrangedSubview(
            createStorageCard(
                title: "通知消息",
                sizeLabel: notificationSizeLabel,
                description: "清理发送的消息，清理后无法找回",
                clearButton: notificationClearButton,
                clearAction: { [weak self] in
                    self?.confirmClearNotifications()
                }
            )
        )

        // 必要文件卡片：不传清理按钮
        storageCardsStackView.addArrangedSubview(
            createStorageCard(
                title: "必要文件",
                sizeLabel: requiredSizeLabel,
                description: "包含运行时所需要的必要文件, 该部分文件大小因当前使用状态而异",
                clearButton: nil,
                clearAction: nil
            )
        )
    }

    /// 创建单张存储空间卡片
    private func createStorageCard(
        title: String,
        sizeLabel: UILabel,
        description: String,
        clearButton: UIButton?,
        clearAction: (() -> Void)?
    ) -> UIView {
        let cardView = UIView()
        cardView.backgroundColor = .secondarySystemGroupedBackground
        cardView.layer.cornerRadius = 12
        cardView.clipsToBounds = true

        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = .systemFont(ofSize: 16, weight: .medium)
        titleLabel.textColor = .label

        sizeLabel.font = .systemFont(ofSize: 20, weight: .semibold)
        sizeLabel.textColor = .label

        let descriptionLabel = UILabel()
        descriptionLabel.text = description
        descriptionLabel.font = .systemFont(ofSize: 12)
        descriptionLabel.textColor = .secondaryLabel
        descriptionLabel.numberOfLines = 0

        let titleStackView = UIStackView()
        titleStackView.axis = .horizontal
        titleStackView.alignment = .center
        titleStackView.spacing = 12

        titleStackView.addArrangedSubview(titleLabel)

        // 只有缓存和通知消息卡片才创建清理按钮
        if let clearButton, let clearAction {
            clearButton.setTitle("清理", for: .normal)
            clearButton.setTitleColor(.white, for: .normal)
            clearButton.titleLabel?.font = .systemFont(
                ofSize: 13,
                weight: .medium
            )
            clearButton.backgroundColor = .systemBlue
            clearButton.layer.cornerRadius = 6
            clearButton.contentEdgeInsets = UIEdgeInsets(
                top: 6,
                left: 16,
                bottom: 6,
                right: 16
            )

            clearButton.addAction(
                UIAction { _ in
                    clearAction()
                },
                for: .touchUpInside
            )

            titleStackView.addArrangedSubview(clearButton)
        }

        let contentStackView = UIStackView(
            arrangedSubviews: [
                titleStackView,
                sizeLabel,
                descriptionLabel,
            ]
        )

        contentStackView.axis = .vertical
        contentStackView.alignment = .fill
        contentStackView.spacing = 10

        cardView.addSubview(contentStackView)
        contentStackView.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            contentStackView.topAnchor.constraint(
                equalTo: cardView.topAnchor,
                constant: 16
            ),
            contentStackView.leadingAnchor.constraint(
                equalTo: cardView.leadingAnchor,
                constant: 16
            ),
            contentStackView.trailingAnchor.constraint(
                equalTo: cardView.trailingAnchor,
                constant: -16
            ),
            contentStackView.bottomAnchor.constraint(
                equalTo: cardView.bottomAnchor,
                constant: -16
            ),
        ])

        return cardView
    }

    // MARK: - 页面布局

    /// 设置页面整体布局
    private func setupLayout() {
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        contentView.translatesAutoresizingMaskIntoConstraints = false
        storageInfoView.translatesAutoresizingMaskIntoConstraints = false
        storageChartView.translatesAutoresizingMaskIntoConstraints = false
        storageCardsStackView.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(scrollView)
        scrollView.addSubview(contentView)

        contentView.addSubview(storageInfoView)
        contentView.addSubview(storageChartView)
        contentView.addSubview(storageCardsStackView)

        NSLayoutConstraint.activate([
            // 滚动视图
            scrollView.topAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.topAnchor
            ),

            scrollView.leadingAnchor.constraint(
                equalTo: view.leadingAnchor
            ),

            scrollView.trailingAnchor.constraint(
                equalTo: view.trailingAnchor
            ),

            scrollView.bottomAnchor.constraint(
                equalTo: view.bottomAnchor
            ),

            // 内容容器
            contentView.topAnchor.constraint(
                equalTo: scrollView.contentLayoutGuide.topAnchor
            ),

            contentView.leadingAnchor.constraint(
                equalTo: scrollView.contentLayoutGuide.leadingAnchor
            ),

            contentView.trailingAnchor.constraint(
                equalTo: scrollView.contentLayoutGuide.trailingAnchor
            ),

            contentView.bottomAnchor.constraint(
                equalTo: scrollView.contentLayoutGuide.bottomAnchor
            ),

            contentView.widthAnchor.constraint(
                equalTo: scrollView.frameLayoutGuide.widthAnchor
            ),

            // 顶部空间统计区域
            storageInfoView.topAnchor.constraint(
                equalTo: contentView.topAnchor,
                constant: 24
            ),

            storageInfoView.leadingAnchor.constraint(
                equalTo: contentView.leadingAnchor,
                constant: 20
            ),

            storageInfoView.trailingAnchor.constraint(
                equalTo: contentView.trailingAnchor,
                constant: -20
            ),

            // 存储空间柱状图
            storageChartView.topAnchor.constraint(
                equalTo: storageInfoView.bottomAnchor,
                constant: 24
            ),

            storageChartView.leadingAnchor.constraint(
                equalTo: contentView.leadingAnchor,
                constant: 20
            ),

            storageChartView.trailingAnchor.constraint(
                equalTo: contentView.trailingAnchor,
                constant: -20
            ),

            // 三张存储空间卡片
            storageCardsStackView.topAnchor.constraint(
                equalTo: storageChartView.bottomAnchor,
                constant: 24
            ),

            storageCardsStackView.leadingAnchor.constraint(
                equalTo: contentView.leadingAnchor,
                constant: 20
            ),

            storageCardsStackView.trailingAnchor.constraint(
                equalTo: contentView.trailingAnchor,
                constant: -20
            ),

            storageCardsStackView.bottomAnchor.constraint(
                equalTo: contentView.bottomAnchor,
                constant: -24
            ),
        ])
    }

    // MARK: - 存储空间统计

    /// 一次性计算所有存储空间大小
    private func calculateAllStorage() {
        DispatchQueue.global(qos: .utility).async {
            let fileManager = FileManager.default

            var stats = StorageStats()

            // 计算整个 App 沙盒占用
            stats.appSize = self.directorySize(
                at: URL(fileURLWithPath: NSHomeDirectory())
            )

            // 计算缓存大小
            for directory in self.cacheDirectories {
                stats.cacheSize += self.directorySize(at: directory)
            }

            // 计算通知消息大小
            if let notificationDirectory = self.notificationDirectory {
                stats.notificationSize = self.directorySize(
                    at: notificationDirectory
                )
            }

            // 计算必要文件大小
            for directory in self.requiredDirectories {
                stats.requiredSize += self.directorySize(at: directory)
            }

            // 获取手机总容量和可用容量
            if let attributes = try? fileManager.attributesOfFileSystem(
                forPath: NSHomeDirectory()
            ) {
                stats.totalSize = (
                    attributes[.systemSize] as? NSNumber
                )?.int64Value ?? 0

                stats.freeSize = (
                    attributes[.systemFreeSize] as? NSNumber
                )?.int64Value ?? 0
            }

            DispatchQueue.main.async {
                self.storageStats = stats
                self.updateStorageDisplay(with: stats)
            }
        }
    }

    /// 递归计算目录大小
    private func directorySize(at url: URL) -> Int64 {
        let fileManager = FileManager.default

        var isDirectory: ObjCBool = false

        guard fileManager.fileExists(
            atPath: url.path,
            isDirectory: &isDirectory
        ) else {
            return 0
        }

        if !isDirectory.boolValue {
            let attributes = try? fileManager.attributesOfItem(
                atPath: url.path
            )

            return (
                attributes?[.size] as? NSNumber
            )?.int64Value ?? 0
        }

        var totalSize: Int64 = 0

        let resourceKeys: [URLResourceKey] = [
            .isRegularFileKey,
            .fileSizeKey,
        ]

        guard let enumerator = fileManager.enumerator(
            at: url,
            includingPropertiesForKeys: resourceKeys,
            options: [],
            errorHandler: { _, _ in
                true
            }
        ) else {
            return 0
        }

        for case let fileURL as URL in enumerator {
            guard let values = try? fileURL.resourceValues(
                forKeys: Set(resourceKeys)
            ) else {
                continue
            }

            if values.isRegularFile == true {
                totalSize += Int64(values.fileSize ?? 0)
            }
        }

        return totalSize
    }

    // MARK: - 更新页面显示

    /// 更新所有存储空间数据
    private func updateStorageDisplay(with stats: StorageStats) {
        storageValueLabel.text = formatStorageSize(
            storageStats.appSize
        )

        cacheSizeLabel.text = formatStorageSize(
            storageStats.cacheSize
        )

        notificationSizeLabel.text = formatStorageSize(
            storageStats.notificationSize
        )

        requiredSizeLabel.text = formatStorageSize(
            storageStats.requiredSize
        )

        // 缓存为 0 B 时隐藏清理按钮
        cacheClearButton.isHidden = stats.cacheSize <= 0

        // 通知消息为 0 B 时隐藏清理按钮
        notificationClearButton.isHidden = stats.notificationSize <= 0

        // 更新手机存储空间占用比例
        if stats.totalSize > 0 {
            let percentage = Double(storageStats.appSize)
                / Double(storageStats.totalSize) * 100

            storageDescriptionLabel.text = String(
                format: "占据手机%.0f%%存储空间",
                percentage
            )
        } else {
            storageDescriptionLabel.text = "占据手机0%存储空间"
        }

        chartNeedsUpdate = true
        view.setNeedsLayout()
        view.layoutIfNeeded()
    }

    /// 将字节数转换为可读的存储单位
    private func formatStorageSize(_ bytes: Int64) -> String {
        let size = max(0, Double(bytes))

        if size < 1024 {
            return String(format: "%.0f B", size)
        } else if size < 1024 * 1024 {
            return String(
                format: "%.1f KB",
                size / 1024
            )
        } else if size < 1024 * 1024 * 1024 {
            return String(
                format: "%.1f MB",
                size / (1024 * 1024)
            )
        } else {
            return String(
                format: "%.2f GB",
                size / (1024 * 1024 * 1024)
            )
        }
    }

    // MARK: - 清理缓存

    /// 清理缓存
    @objc private func clearCache() {
        let alert = UIAlertController(
            title: "清理缓存",
            message: "确定要清理缓存吗？清理不会影响正常使用",
            preferredStyle: .alert
        )

        alert.addAction(
            UIAlertAction(
                title: "取消",
                style: .cancel
            )
        )

        alert.addAction(
            UIAlertAction(
                title: "清理",
                style: .destructive
            ) { [weak self] _ in
                self?.performClearCache()
            }
        )

        present(alert, animated: true)
    }

    /// 执行缓存清理
    private func performClearCache() {
        DispatchQueue.global(qos: .utility).async {
            var hasError = false

            for directory in self.cacheDirectories {
                if !self.clearDirectoryContents(at: directory) {
                    hasError = true
                }
            }

            DispatchQueue.main.async {
                self.calculateAllStorage()

                let message = hasError
                    ? "部分缓存清理失败，请稍后重试"
                    : "缓存清理完成"

                let alert = UIAlertController(
                    title: "提示",
                    message: message,
                    preferredStyle: .alert
                )

                alert.addAction(
                    UIAlertAction(title: "确定", style: .default)
                )

                self.present(alert, animated: true)
            }
        }
    }

    // MARK: - 清理通知消息

    /// 确认清理通知消息
    @objc private func confirmClearNotifications() {
        let alert = UIAlertController(
            title: "清理通知消息",
            message: "清理发送的消息，清理后无法找回，确定要清理吗？",
            preferredStyle: .alert
        )

        alert.addAction(
            UIAlertAction(
                title: "取消",
                style: .cancel
            )
        )

        alert.addAction(
            UIAlertAction(
                title: "确定清理",
                style: .destructive
            ) { [weak self] _ in
                self?.performClearNotifications()
            }
        )

        present(alert, animated: true)
    }

    /// 执行通知消息清理
    private func performClearNotifications() {
        guard let notificationDirectory else {
            return
        }

        DispatchQueue.global(qos: .utility).async {
            var success = true

            var isDirectory: ObjCBool = false

            if FileManager.default.fileExists(
                atPath: notificationDirectory.path,
                isDirectory: &isDirectory
            ) {
                success = self.clearDirectoryContents(
                    at: notificationDirectory
                )
            }

            DispatchQueue.main.async {
                self.calculateAllStorage()

                let message = success
                    ? "通知消息清理完成"
                    : "通知消息清理失败，请稍后重试"

                let resultAlert = UIAlertController(
                    title: "提示",
                    message: message,
                    preferredStyle: .alert
                )

                resultAlert.addAction(
                    UIAlertAction(title: "确定", style: .default)
                )

                self.present(resultAlert, animated: true)
            }
        }
    }

    // MARK: - 文件清理工具

    /// 清理指定目录下的内容，保留目录本身
    private func clearDirectoryContents(at directory: URL) -> Bool {
        let fileManager = FileManager.default

        guard let contents = try? fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil,
            options: []
        ) else {
            return !fileManager.fileExists(atPath: directory.path)
        }

        var success = true

        for fileURL in contents {
            do {
                try fileManager.removeItem(at: fileURL)
            } catch {
                success = false
            }
        }

        return success
    }
}
