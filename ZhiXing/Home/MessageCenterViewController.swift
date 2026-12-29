//
//  MessageCenterViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import UIKit

/// 消息中心页面
/// 展示待办提醒等站内消息，支持未读标记、左滑删除以及点击待办消息直达「我的待办」查看
/// 使用公共导航栏，全面适配浅色与深色模式
final class MessageCenterViewController: UIViewController {
    private enum MessageFilter: Int, CaseIterable {
        case all = 0
        case todo = 1
        case system = 2

        var title: String {
            switch self {
            case .all: return "全部"
            case .todo: return "待办事项"
            case .system: return "系统消息"
            }
        }
    }

    private var currentFilter: MessageFilter = .all
    private var messages: [AppMessageItem] = []

    private let filterContainerView = UIView()
    private let filterPillsStack = UIStackView()
    private var filterButtons: [UIButton] = []
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let emptyContainerView = UIView()
    private let emptyTitleLabel = UILabel()
    private let emptySubtitleLabel = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = SettingsStyle.pageBackgroundColor
        setupNavigationBar()
        setupFilterBar()
        setupTableView()
        setupEmptyView()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleMessagesChanged),
            name: AppMessageDataStore.didChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleGlassAppearanceChanged),
            name: AppGlassTheme.didChangeNotification,
            object: nil
        )

        reloadMessages()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            renderFilterPills()
        }
    }

    @objc private func handleGlassAppearanceChanged() {
        renderFilterPills()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        TodoNotificationManager.shared.syncDeliveredNotifications()
        reloadMessages()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - 导航栏

    private func setupNavigationBar() {
        navigationItem.largeTitleDisplayMode = .never
        setupCustomNavigationBar(
            title: "消息中心",
            rightActions: [
                NavigationAction(
                    imageName: "ellipsis",
                    accessibilityLabel: "更多操作",
                    action: { [weak self] in
                        self?.showMoreMenu()
                    }
                ),
            ]
        )
    }

    // MARK: - 分类筛选栏（对齐股票首页独立圆角胶囊 Tab 风格）

    private func setupFilterBar() {
        filterContainerView.backgroundColor = .clear
        filterContainerView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(filterContainerView)

        filterPillsStack.axis = .horizontal
        filterPillsStack.spacing = 8
        filterPillsStack.alignment = .center
        filterPillsStack.translatesAutoresizingMaskIntoConstraints = false
        filterContainerView.addSubview(filterPillsStack)

        filterButtons.removeAll()
        for filter in MessageFilter.allCases {
            let btn = UIButton(type: .system)
            btn.setTitle(filter.title, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .semibold)
            btn.layer.cornerRadius = 16
            btn.layer.cornerCurve = .continuous
            btn.applyContentInsets(UIEdgeInsets(top: 6, left: 16, bottom: 6, right: 16))
            btn.tag = filter.rawValue
            btn.addTarget(self, action: #selector(filterButtonTapped(_:)), for: .touchUpInside)
            filterButtons.append(btn)
            filterPillsStack.addArrangedSubview(btn)
        }
        filterPillsStack.addArrangedSubview(UIView())

        NSLayoutConstraint.activate([
            filterContainerView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            filterContainerView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            filterContainerView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            filterContainerView.heightAnchor.constraint(equalToConstant: 42),

            filterPillsStack.centerYAnchor.constraint(equalTo: filterContainerView.centerYAnchor),
            filterPillsStack.leadingAnchor.constraint(equalTo: filterContainerView.leadingAnchor, constant: 16),
            filterPillsStack.trailingAnchor.constraint(equalTo: filterContainerView.trailingAnchor, constant: -16),
        ])

        renderFilterPills()
    }

    private func renderFilterPills() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        let glassOn = AppGlassTheme.isEnabled
        let inactiveBg: UIColor = glassOn
            ? AppGlassTheme.cardTintColor(level: .regular)
            : (isDark
                ? MarketTheme.softFill.withAlphaComponent(0.72)
                : UIColor.white.withAlphaComponent(0.78))
        let inactiveBorder = glassOn
            ? AppGlassTheme.cardBorderColor(level: .regular).resolvedColor(with: traitCollection).cgColor
            : UIColor.clear.cgColor

        for (i, filter) in MessageFilter.allCases.enumerated() where filterButtons.indices.contains(i) {
            let active = (filter == currentFilter)
            let btn = filterButtons[i]
            btn.backgroundColor = active ? .label : inactiveBg
            btn.applyForegroundColor(active ? .systemBackground : .secondaryLabel)
            btn.layer.borderWidth = (!active && glassOn) ? 1.0 : 0
            btn.layer.borderColor = inactiveBorder
        }
    }

    // MARK: - 列表与空状态

    private func setupTableView() {
        tableView.backgroundColor = SettingsStyle.pageBackgroundColor
        tableView.separatorColor = SettingsStyle.separatorColor
        tableView.separatorInset = UIEdgeInsets(top: 0, left: 62, bottom: 0, right: 16)
        if #available(iOS 15.0, *) {
            tableView.sectionHeaderTopPadding = 0
        }
        tableView.tableHeaderView = UIView(frame: CGRect(x: 0, y: 0, width: 0, height: 6))
        tableView.tableFooterView = UIView(frame: CGRect(x: 0, y: 0, width: 0, height: 16))
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(MessageRowCell.self, forCellReuseIdentifier: MessageRowCell.reuseIdentifier)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: filterContainerView.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    private func setupEmptyView() {
        emptyContainerView.isHidden = true
        emptyContainerView.translatesAutoresizingMaskIntoConstraints = false

        let iconView = UIImageView(
            image: UIImage(
                systemName: "bell.slash",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 34, weight: .light)
            )
        )
        iconView.tintColor = .tertiaryLabel
        iconView.translatesAutoresizingMaskIntoConstraints = false

        emptyTitleLabel.text = "暂无消息"
        emptyTitleLabel.font = .systemFont(ofSize: 15, weight: .medium)
        emptyTitleLabel.textColor = .secondaryLabel
        emptyTitleLabel.translatesAutoresizingMaskIntoConstraints = false

        emptySubtitleLabel.text = "待办到点提醒后会自动记录在这里"
        emptySubtitleLabel.font = .systemFont(ofSize: 12)
        emptySubtitleLabel.textColor = .tertiaryLabel
        emptySubtitleLabel.translatesAutoresizingMaskIntoConstraints = false

        let stack = UIStackView(arrangedSubviews: [iconView, emptyTitleLabel, emptySubtitleLabel])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false

        emptyContainerView.addSubview(stack)
        view.addSubview(emptyContainerView)

        NSLayoutConstraint.activate([
            emptyContainerView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            emptyContainerView.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -32),
            stack.topAnchor.constraint(equalTo: emptyContainerView.topAnchor),
            stack.leadingAnchor.constraint(equalTo: emptyContainerView.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: emptyContainerView.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: emptyContainerView.bottomAnchor),
        ])
    }

    // MARK: - 数据与操作

    @objc private func handleMessagesChanged() {
        reloadMessages()
    }

    @objc private func filterButtonTapped(_ sender: UIButton) {
        guard let next = MessageFilter(rawValue: sender.tag), next != currentFilter else { return }
        currentFilter = next
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        UIView.animate(withDuration: 0.18) {
            self.renderFilterPills()
        }
        reloadMessages()
    }

    private func reloadMessages() {
        let allMessages = AppMessageDataStore.shared.loadMessages()
        switch currentFilter {
        case .all:
            messages = allMessages
            emptyTitleLabel.text = "暂无消息"
            emptySubtitleLabel.text = "待办到点提醒后会自动记录在这里"
        case .todo:
            messages = allMessages.filter { $0.category == .todoReminder }
            emptyTitleLabel.text = "暂无待办事项消息"
            emptySubtitleLabel.text = "待办到点提醒后会自动记录在这里"
        case .system:
            messages = allMessages.filter { $0.category == .system }
            emptyTitleLabel.text = "暂无系统消息"
            emptySubtitleLabel.text = "后续系统通知会展示在这里"
        }
        emptyContainerView.isHidden = !messages.isEmpty
        tableView.reloadData()
    }

    private func showMoreMenu() {
        let sheet = UIAlertController(title: nil, message: nil, preferredStyle: .actionSheet)
        sheet.addAction(
            UIAlertAction(title: "全部标为已读", style: .default) { [weak self] _ in
                AppMessageDataStore.shared.markAllAsRead()
                self?.reloadMessages()
            }
        )
        sheet.addAction(
            UIAlertAction(title: "清空全部消息", style: .destructive) { [weak self] _ in
                AppMessageDataStore.shared.clearAll()
                self?.reloadMessages()
            }
        )
        sheet.addAction(UIAlertAction(title: "取消", style: .cancel))

        if let popover = sheet.popoverPresentationController {
            popover.barButtonItem = navigationItem.rightBarButtonItem
        }
        present(sheet, animated: true)
    }
}

// MARK: - UITableViewDataSource & UITableViewDelegate

extension MessageCenterViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_: UITableView, heightForHeaderInSection _: Int) -> CGFloat {
        0.01
    }

    func tableView(_: UITableView, viewForHeaderInSection _: Int) -> UIView? {
        UIView()
    }

    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int {
        messages.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(
            withIdentifier: MessageRowCell.reuseIdentifier,
            for: indexPath
        ) as? MessageRowCell else {
            return UITableViewCell()
        }
        cell.configure(with: messages[indexPath.row])
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        var message = messages[indexPath.row]
        AppMessageDataStore.shared.markAsRead(id: message.id)
        message.isRead = true

        let relatedQuote = (message.category == .system) ? resolveRelatedQuote(from: message) : nil
        let detailVC = MessageDetailViewController(message: message, relatedQuote: relatedQuote)
        detailVC.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(detailVC, animated: true)
    }

    /// 从行情/基金提醒消息中解析对应的股票或基金并匹配实时报价对象
    private func resolveRelatedQuote(from message: AppMessageItem) -> MarketQuote? {
        let allKnown = MarketStore.shared.watchlist
            + MarketService.shared.allIndicesCatalog
            + MarketService.shared.hotStocksCatalog
            + MarketService.shared.hotFundsCatalog
            + MarketService.shared.hotCommoditiesCatalog

        // 1. 从正文或标题括号（兼容半角 () 与全角 （））中提取代码，如 "博时港股红利ETF发起式联接C（014520）" / "标普500LOF (161125)"
        let combined = "\(message.body)\n\(message.title)"
        var extractedCode: String?
        if let regex = try? NSRegularExpression(pattern: #"[(\（]([A-Za-z0-9._^-]{1,12})[)\）]"#),
           let match = regex.firstMatch(in: combined, range: NSRange(combined.startIndex..., in: combined)),
           let r = Range(match.range(at: 1), in: combined)
        {
            extractedCode = String(combined[r])
        }

        // 2. 从正文或标题书名号中提取名称，如 "「博时港股红利ETF发起式联接C（014520）」" / "已设置「标普500LOF」行情提醒"
        var extractedName: String?
        if let regex = try? NSRegularExpression(pattern: #"「([^」]+)」"#) {
            for source in [message.body, message.title] {
                if let match = regex.firstMatch(in: source, range: NSRange(source.startIndex..., in: source)),
                   let r = Range(match.range(at: 1), in: source)
                {
                    let raw = String(source[r]).trimmingCharacters(in: .whitespacesAndNewlines)
                    // 去掉末尾附带的 (code) 或 （code）
                    if let paren = raw.range(of: #"\s*[(\（][A-Za-z0-9._^-]{1,12}[)\）]$"#, options: .regularExpression) {
                        extractedName = String(raw[..<paren.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
                    } else {
                        extractedName = raw
                    }
                    break
                }
            }
        }

        let isFundContext = (
            message.title.contains("基金")
                || message.body.contains("申购")
                || message.body.contains("限额")
                || message.body.contains("净值")
                || (extractedName?.contains("联接") == true)
        )

        if let code = extractedCode {
            let matches = allKnown.filter { $0.code.caseInsensitiveCompare(code) == .orderedSame }
            if isFundContext, let fundMatch = matches.first(where: { $0.kind == .fund }) {
                return fundMatch
            }
            if let first = matches.first {
                return first
            }
        }
        if let name = extractedName,
           let matched = allKnown.first(where: { $0.name == name || $0.shortName == name })
        {
            return matched
        }
        if let code = extractedCode {
            let clean = code.uppercased()
            let name = extractedName ?? code
            if isFundContext, clean.count == 6, clean.allSatisfy(\.isNumber),
               !MarketService.isExchangeTradedETF(code: clean, name: name)
            {
                return MarketQuote(
                    id: "fund_\(clean)",
                    code: clean,
                    name: name,
                    shortName: String(name.prefix(6)),
                    kind: .fund,
                    region: .fund,
                    price: 0,
                    prevClose: 0,
                    open: 0,
                    high: 0,
                    low: 0,
                    change: 0,
                    changePercent: 0,
                    volumeText: "--",
                    turnoverRateText: "--",
                    peText: "--",
                    marketCapText: "--"
                )
            }

            let (id, region): (String, MarketRegion) = {
                if clean.hasPrefix("6") || clean.hasPrefix("5") { return ("sh\(clean)", .cnSH) }
                if clean.hasPrefix("0") || clean.hasPrefix("3") || clean.hasPrefix("1") { return ("sz\(clean)", .cnSZ) }
                if clean.count == 5, clean.allSatisfy(\.isNumber) { return ("hk\(clean)", .hk) }
                return ("us\(clean)", .us)
            }()
            return MarketQuote(
                id: id,
                code: code,
                name: name,
                shortName: String(name.prefix(4)),
                kind: .stock,
                region: region,
                price: 0,
                prevClose: 0,
                open: 0,
                high: 0,
                low: 0,
                change: 0,
                changePercent: 0,
                volumeText: "--",
                turnoverRateText: "--",
                peText: "--",
                marketCapText: "--"
            )
        }
        return nil
    }

    func tableView(
        _: UITableView,
        trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath
    ) -> UISwipeActionsConfiguration? {
        let message = messages[indexPath.row]
        let deleteAction = UIContextualAction(style: .destructive, title: "删除") { [weak self] _, _, done in
            AppMessageDataStore.shared.deleteMessage(id: message.id)
            self?.reloadMessages()
            done(true)
        }
        return UISwipeActionsConfiguration(actions: [deleteAction])
    }
}

// MARK: - 消息列表 Cell

private final class MessageRowCell: UITableViewCell {
    static let reuseIdentifier = "MessageRowCell"

    private let iconContainer = UIView()
    private let iconImageView = UIImageView()
    private let unreadDotView = UIView()
    private let titleLabel = UILabel()
    private let timeLabel = UILabel()
    private let bodyLabel = UILabel()
    private let categoryBadgeLabel = UILabel()
    private let arrowImageView = UIImageView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        backgroundColor = SettingsStyle.cardBackgroundColor

        iconContainer.backgroundColor = TodoSemanticColors.primarySoftBackground
        iconContainer.layer.cornerRadius = 18
        iconContainer.translatesAutoresizingMaskIntoConstraints = false

        iconImageView.tintColor = AppTheme.primaryColor
        iconImageView.contentMode = .scaleAspectFit
        iconImageView.translatesAutoresizingMaskIntoConstraints = false
        iconContainer.addSubview(iconImageView)

        unreadDotView.backgroundColor = .systemRed
        unreadDotView.layer.cornerRadius = 4
        unreadDotView.translatesAutoresizingMaskIntoConstraints = false

        titleLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        titleLabel.textColor = .label
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        timeLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        timeLabel.textColor = .tertiaryLabel
        timeLabel.textAlignment = .right
        timeLabel.translatesAutoresizingMaskIntoConstraints = false

        bodyLabel.font = .systemFont(ofSize: 13)
        bodyLabel.textColor = .secondaryLabel
        bodyLabel.numberOfLines = 2
        bodyLabel.translatesAutoresizingMaskIntoConstraints = false

        categoryBadgeLabel.font = .systemFont(ofSize: 10, weight: .medium)
        categoryBadgeLabel.layer.cornerRadius = 5
        categoryBadgeLabel.clipsToBounds = true
        categoryBadgeLabel.translatesAutoresizingMaskIntoConstraints = false

        arrowImageView.image = UIImage(
            systemName: "chevron.right",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .medium)
        )
        arrowImageView.tintColor = .tertiaryLabel
        arrowImageView.contentMode = .scaleAspectFit
        arrowImageView.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(iconContainer)
        contentView.addSubview(unreadDotView)
        contentView.addSubview(titleLabel)
        contentView.addSubview(timeLabel)
        contentView.addSubview(bodyLabel)
        contentView.addSubview(categoryBadgeLabel)
        contentView.addSubview(arrowImageView)

        NSLayoutConstraint.activate([
            iconContainer.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 14),
            iconContainer.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            iconContainer.widthAnchor.constraint(equalToConstant: 36),
            iconContainer.heightAnchor.constraint(equalToConstant: 36),

            iconImageView.centerXAnchor.constraint(equalTo: iconContainer.centerXAnchor),
            iconImageView.centerYAnchor.constraint(equalTo: iconContainer.centerYAnchor),
            iconImageView.widthAnchor.constraint(equalToConstant: 18),
            iconImageView.heightAnchor.constraint(equalToConstant: 18),

            unreadDotView.topAnchor.constraint(equalTo: iconContainer.topAnchor, constant: -1),
            unreadDotView.trailingAnchor.constraint(equalTo: iconContainer.trailingAnchor, constant: 1),
            unreadDotView.widthAnchor.constraint(equalToConstant: 8),
            unreadDotView.heightAnchor.constraint(equalToConstant: 8),

            arrowImageView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -14),
            arrowImageView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            arrowImageView.widthAnchor.constraint(equalToConstant: 10),
            arrowImageView.heightAnchor.constraint(equalToConstant: 14),

            timeLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            timeLabel.trailingAnchor.constraint(equalTo: arrowImageView.leadingAnchor, constant: -8),

            titleLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 11),
            titleLabel.leadingAnchor.constraint(equalTo: iconContainer.trailingAnchor, constant: 12),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: timeLabel.leadingAnchor, constant: -8),

            bodyLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 4),
            bodyLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            bodyLabel.trailingAnchor.constraint(equalTo: arrowImageView.leadingAnchor, constant: -8),

            categoryBadgeLabel.topAnchor.constraint(equalTo: bodyLabel.bottomAnchor, constant: 6),
            categoryBadgeLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            categoryBadgeLabel.heightAnchor.constraint(equalToConstant: 18),
            categoryBadgeLabel.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -11),
        ])

        timeLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
    }

    func configure(with item: AppMessageItem) {
        let symbolName = (item.category == .todoReminder) ? "checkmark.circle.fill" : "bell.fill"
        iconImageView.image = UIImage(systemName: symbolName)
        unreadDotView.isHidden = item.isRead

        titleLabel.text = item.title
        titleLabel.font = .systemFont(ofSize: 15, weight: item.isRead ? .regular : .semibold)
        bodyLabel.text = item.body
        timeLabel.text = formatTime(item.createdAt)
        arrowImageView.isHidden = false

        categoryBadgeLabel.text = "  \(item.category.displayTitle)  "
        switch item.category {
        case .todoReminder:
            categoryBadgeLabel.textColor = AppTheme.primaryColor
            categoryBadgeLabel.backgroundColor = TodoSemanticColors.primarySoftBackground
        case .system:
            categoryBadgeLabel.textColor = .secondaryLabel
            categoryBadgeLabel.backgroundColor = .tertiarySystemGroupedBackground
        }
    }

    private func formatTime(_ date: Date) -> String {
        let calendar = Calendar.current
        let timeFormatter = DateFormatter()
        timeFormatter.dateFormat = "HH:mm"
        let hm = timeFormatter.string(from: date)

        if calendar.isDateInToday(date) {
            return hm
        }
        if calendar.isDateInYesterday(date) {
            return "昨天 \(hm)"
        }
        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "zh_CN")
        dateFormatter.dateFormat = "M月d日 \(hm)"
        return dateFormatter.string(from: date)
    }
}

// MARK: - 消息详情页

/// 单条站内消息完整详情页（展示未截断的标题、完整正文、精确时间，并支持一键跳转关联待办或基金/股票详情）
private final class MessageDetailViewController: UIViewController {
    private let message: AppMessageItem
    private let relatedQuote: MarketQuote?

    private let scrollView = UIScrollView()
    private let cardView = UIView()

    init(message: AppMessageItem, relatedQuote: MarketQuote?) {
        self.message = message
        self.relatedQuote = relatedQuote
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = SettingsStyle.pageBackgroundColor
        setupNavigationBar()
        setupContent()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleGlassChanged),
            name: AppGlassTheme.didChangeNotification,
            object: nil
        )
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            cardView.zx_refreshGlassSurfaceIfNeeded()
        }
    }

    @objc private func handleGlassChanged() {
        cardView.zx_refreshGlassSurfaceIfNeeded()
    }

    private func setupNavigationBar() {
        navigationItem.largeTitleDisplayMode = .never
        setupCustomNavigationBar(
            title: "消息详情",
            rightActions: [
                NavigationAction(
                    imageName: "trash",
                    accessibilityLabel: "删除消息",
                    action: { [weak self] in
                        self?.confirmDelete()
                    },
                    pointSize: 14,
                    weight: .regular
                ),
            ]
        )
    }

    private func setupContent() {
        scrollView.alwaysBounceVertical = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        cardView.backgroundColor = SettingsStyle.cardBackgroundColor
        cardView.layer.cornerRadius = 16
        cardView.layer.cornerCurve = .continuous
        cardView.clipsToBounds = true
        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.zx_configureGlassSurface(
            cornerRadius: 16,
            level: .regular,
            solidBackground: SettingsStyle.cardBackgroundColor,
            showsShadow: false
        )
        scrollView.addSubview(cardView)

        let iconContainer = UIView()
        iconContainer.backgroundColor = TodoSemanticColors.primarySoftBackground
        iconContainer.layer.cornerRadius = 20
        iconContainer.translatesAutoresizingMaskIntoConstraints = false

        let symbolName = (message.category == .todoReminder) ? "checkmark.circle.fill" : "bell.fill"
        let iconView = UIImageView(image: UIImage(systemName: symbolName))
        iconView.tintColor = AppTheme.primaryColor
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconContainer.addSubview(iconView)

        let badgeLabel = UILabel()
        badgeLabel.text = "  \(message.category.displayTitle)  "
        badgeLabel.font = .systemFont(ofSize: 11, weight: .semibold)
        badgeLabel.layer.cornerRadius = 6
        badgeLabel.clipsToBounds = true
        badgeLabel.translatesAutoresizingMaskIntoConstraints = false
        switch message.category {
        case .todoReminder:
            badgeLabel.textColor = AppTheme.primaryColor
            badgeLabel.backgroundColor = TodoSemanticColors.primarySoftBackground
        case .system:
            badgeLabel.textColor = .secondaryLabel
            badgeLabel.backgroundColor = .tertiarySystemGroupedBackground
        }

        let timeFormatter = DateFormatter()
        timeFormatter.locale = Locale(identifier: "zh_CN")
        timeFormatter.dateFormat = "yyyy年M月d日 HH:mm"

        let timeLabel = UILabel()
        timeLabel.text = timeFormatter.string(from: message.createdAt)
        timeLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        timeLabel.textColor = .tertiaryLabel
        timeLabel.translatesAutoresizingMaskIntoConstraints = false

        let metaStack = UIStackView(arrangedSubviews: [badgeLabel, timeLabel])
        metaStack.axis = .vertical
        metaStack.alignment = .leading
        metaStack.spacing = 4
        metaStack.translatesAutoresizingMaskIntoConstraints = false

        let headerRow = UIStackView(arrangedSubviews: [iconContainer, metaStack])
        headerRow.axis = .horizontal
        headerRow.alignment = .center
        headerRow.spacing = 12
        headerRow.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = UILabel()
        titleLabel.text = message.title
        titleLabel.font = .systemFont(ofSize: 18, weight: .bold)
        titleLabel.textColor = .label
        titleLabel.numberOfLines = 0
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        let divider = UIView()
        divider.backgroundColor = SettingsStyle.separatorColor
        divider.translatesAutoresizingMaskIntoConstraints = false

        let bodyTextView = UITextView()
        bodyTextView.backgroundColor = .clear
        bodyTextView.isEditable = false
        bodyTextView.isScrollEnabled = false
        bodyTextView.isSelectable = true
        bodyTextView.textContainerInset = .zero
        bodyTextView.textContainer.lineFragmentPadding = 0
        bodyTextView.dataDetectorTypes = [.link]
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 6
        bodyTextView.attributedText = NSAttributedString(
            string: message.body,
            attributes: [
                .font: UIFont.systemFont(ofSize: 15, weight: .regular),
                .foregroundColor: UIColor.label,
                .paragraphStyle: paragraph,
            ]
        )
        bodyTextView.translatesAutoresizingMaskIntoConstraints = false

        let contentStack = UIStackView(arrangedSubviews: [headerRow, titleLabel, divider, bodyTextView])
        contentStack.axis = .vertical
        contentStack.spacing = 14
        contentStack.setCustomSpacing(16, after: headerRow)
        contentStack.setCustomSpacing(16, after: divider)
        contentStack.translatesAutoresizingMaskIntoConstraints = false

        if let actionButton = makeRelatedActionButton() {
            contentStack.setCustomSpacing(22, after: bodyTextView)
            contentStack.addArrangedSubview(actionButton)
            actionButton.heightAnchor.constraint(equalToConstant: 44).isActive = true
        }

        cardView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            cardView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 12),
            cardView.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 16),
            cardView.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -16),
            cardView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -24),

            iconContainer.widthAnchor.constraint(equalToConstant: 40),
            iconContainer.heightAnchor.constraint(equalToConstant: 40),
            iconView.centerXAnchor.constraint(equalTo: iconContainer.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: iconContainer.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 20),
            iconView.heightAnchor.constraint(equalToConstant: 20),

            badgeLabel.heightAnchor.constraint(equalToConstant: 20),
            divider.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),

            contentStack.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 18),
            contentStack.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 16),
            contentStack.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -16),
            contentStack.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -18),
        ])
    }

    private func makeRelatedActionButton() -> UIButton? {
        if message.category == .todoReminder {
            let btn = makePrimaryActionButton(title: "前往「我的待办」查看", symbol: "calendar")
            btn.addTarget(self, action: #selector(openRelatedTodo), for: .touchUpInside)
            return btn
        }
        if let quote = relatedQuote {
            let label = quote.kind == .fund ? "查看基金详情" : "查看行情详情"
            let title = quote.name.isEmpty ? label : "\(label) · \(quote.shortName)"
            let btn = makePrimaryActionButton(title: title, symbol: "chart.line.uptrend.xyaxis")
            btn.addTarget(self, action: #selector(openRelatedQuote), for: .touchUpInside)
            return btn
        }
        return nil
    }

    private func makePrimaryActionButton(title: String, symbol: String) -> UIButton {
        let btn = UIButton(type: .system)
        btn.backgroundColor = AppTheme.primaryColor
        btn.tintColor = .white
        btn.setTitleColor(.white, for: .normal)
        btn.setTitle("  \(title)", for: .normal)
        btn.setImage(
            UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .semibold)),
            for: .normal
        )
        btn.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        btn.layer.cornerRadius = 12
        btn.layer.cornerCurve = .continuous
        btn.translatesAutoresizingMaskIntoConstraints = false
        return btn
    }

    @objc private func openRelatedTodo() {
        let todosVC = MyTodosViewController()
        if let relatedId = message.relatedTodoId,
           let existingTodo = HomeTodoDataStore.shared.loadItems().first(where: { $0.id == relatedId })
        {
            todosVC.initialSelectedDate = message.relatedTodoDate ?? existingTodo.scheduledDate
        } else if let relatedDate = message.relatedTodoDate {
            todosVC.initialSelectedDate = relatedDate
        }
        todosVC.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(todosVC, animated: true)
    }

    @objc private func openRelatedQuote() {
        guard let quote = relatedQuote else { return }
        let detailVC: UIViewController = quote.kind == .fund
            ? MarketFundDetailViewController(quote: quote)
            : MarketStockDetailViewController(quote: quote)
        detailVC.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(detailVC, animated: true)
    }

    private func confirmDelete() {
        let alert = UIAlertController(
            title: "删除消息",
            message: "确定要删除这条消息吗？删除后将无法恢复。",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "删除", style: .destructive) { [weak self] _ in
            guard let self else { return }
            AppMessageDataStore.shared.deleteMessage(id: self.message.id)
            self.navigationController?.popViewController(animated: true)
        })
        present(alert, animated: true)
    }
}
