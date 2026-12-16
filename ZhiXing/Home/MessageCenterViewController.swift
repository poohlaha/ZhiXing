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
    private enum MessageFilter: Int {
        case all = 0
        case todo = 1
        case system = 2
    }

    private var currentFilter: MessageFilter = .all
    private var messages: [AppMessageItem] = []

    private let filterContainerView = UIView()
    private let filterSegmentedControl = UISegmentedControl(items: ["全部", "待办事项", "系统消息"])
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

        reloadMessages()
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

    // MARK: - 分类筛选栏

    private func setupFilterBar() {
        filterContainerView.backgroundColor = SettingsStyle.pageBackgroundColor
        filterContainerView.translatesAutoresizingMaskIntoConstraints = false

        filterSegmentedControl.selectedSegmentIndex = 0
        filterSegmentedControl.addTarget(self, action: #selector(filterChanged), for: .valueChanged)
        filterSegmentedControl.translatesAutoresizingMaskIntoConstraints = false

        filterContainerView.addSubview(filterSegmentedControl)
        view.addSubview(filterContainerView)

        NSLayoutConstraint.activate([
            filterContainerView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            filterContainerView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            filterContainerView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            filterSegmentedControl.topAnchor.constraint(equalTo: filterContainerView.topAnchor, constant: 10),
            filterSegmentedControl.leadingAnchor.constraint(equalTo: filterContainerView.leadingAnchor, constant: 16),
            filterSegmentedControl.trailingAnchor.constraint(equalTo: filterContainerView.trailingAnchor, constant: -16),
            filterSegmentedControl.heightAnchor.constraint(equalToConstant: 34),
            filterSegmentedControl.bottomAnchor.constraint(equalTo: filterContainerView.bottomAnchor, constant: -6),
        ])
    }

    // MARK: - 列表与空状态

    private func setupTableView() {
        tableView.backgroundColor = SettingsStyle.pageBackgroundColor
        tableView.separatorColor = SettingsStyle.separatorColor
        tableView.separatorInset = UIEdgeInsets(top: 0, left: 62, bottom: 0, right: 16)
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

    @objc private func filterChanged() {
        currentFilter = MessageFilter(rawValue: filterSegmentedControl.selectedSegmentIndex) ?? .all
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
        let message = messages[indexPath.row]
        AppMessageDataStore.shared.markAsRead(id: message.id)

        if message.category == .todoReminder {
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
            return
        }

        if let quote = resolveStockQuote(from: message) {
            let detailVC: UIViewController = quote.kind == .fund
                ? MarketFundDetailViewController(quote: quote)
                : MarketStockDetailViewController(quote: quote)
            detailVC.hidesBottomBarWhenPushed = true
            navigationController?.pushViewController(detailVC, animated: true)
        }
    }

    /// 从行情提醒消息中解析对应的股票/基金并匹配实时报价对象
    private func resolveStockQuote(from message: AppMessageItem) -> MarketQuote? {
        let allKnown = MarketStore.shared.watchlist
            + MarketService.shared.allIndicesCatalog
            + MarketService.shared.hotStocksCatalog
            + MarketService.shared.hotFundsCatalog
            + MarketService.shared.hotCommoditiesCatalog

        // 1. 优先从正文括号提取股票代码，如 "标普500LOF (161125)"
        var extractedCode: String?
        if let regex = try? NSRegularExpression(pattern: #"\(([A-Za-z0-9._^-]{1,12})\)"#),
           let match = regex.firstMatch(in: message.body, range: NSRange(message.body.startIndex..., in: message.body)),
           let r = Range(match.range(at: 1), in: message.body)
        {
            extractedCode = String(message.body[r])
        }

        // 2. 尝试从标题书名号提取股票名称，如 "已设置「标普500LOF」行情提醒"
        var extractedName: String?
        if let regex = try? NSRegularExpression(pattern: #"「([^」]+)」"#),
           let match = regex.firstMatch(in: message.title, range: NSRange(message.title.startIndex..., in: message.title)),
           let r = Range(match.range(at: 1), in: message.title)
        {
            extractedName = String(message.title[r])
        }

        if let code = extractedCode,
           let matched = allKnown.first(where: { $0.code.caseInsensitiveCompare(code) == .orderedSame })
        {
            return matched
        }
        if let name = extractedName,
           let matched = allKnown.first(where: { $0.name == name || $0.shortName == name })
        {
            return matched
        }
        if let code = extractedCode {
            let clean = code.uppercased()
            let (id, region): (String, MarketRegion) = {
                if clean.hasPrefix("6") || clean.hasPrefix("5") { return ("sh\(clean)", .cnSH) }
                if clean.hasPrefix("0") || clean.hasPrefix("3") || clean.hasPrefix("1") { return ("sz\(clean)", .cnSZ) }
                if clean.count == 5, clean.allSatisfy(\.isNumber) { return ("hk\(clean)", .hk) }
                return ("us\(clean)", .us)
            }()
            let name = extractedName ?? code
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
        arrowImageView.isHidden = item.category != .todoReminder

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
