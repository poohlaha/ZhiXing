//
//  FeedbackHistoryViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/11.
//

import UIKit

/// 反馈与投诉历史记录页面
final class FeedbackHistoryViewController: UIViewController {
    // MARK: - 数据

    private var records: [FeedbackRecord] = []

    private lazy var dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter
    }()

    // MARK: - 页面组件

    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let emptyContainerView = UIView()

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = SettingsStyle.pageBackgroundColor
        setupNavigationBar()
        setupTableView()
        setupEmptyState()
        reloadData()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        reloadData()
    }

    // MARK: - 导航栏

    private func setupNavigationBar() {
        setupCustomNavigationBar(title: "反馈记录")
    }

    // MARK: - 列表布局

    private func setupTableView() {
        tableView.backgroundColor = SettingsStyle.pageBackgroundColor
        tableView.delegate = self
        tableView.dataSource = self
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 110
        tableView.register(
            FeedbackHistoryCell.self,
            forCellReuseIdentifier: FeedbackHistoryCell.reuseIdentifier
        )
        tableView.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    private func setupEmptyState() {
        emptyContainerView.translatesAutoresizingMaskIntoConstraints = false

        let iconView = UIImageView(image: UIImage(systemName: "tray"))
        iconView.tintColor = .tertiaryLabel
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = UILabel()
        titleLabel.text = "暂无反馈记录"
        titleLabel.font = .systemFont(ofSize: 15, weight: .medium)
        titleLabel.textColor = .secondaryLabel
        titleLabel.textAlignment = .center
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        let subtitleLabel = UILabel()
        subtitleLabel.text = "提交的问题与建议会保存在这里"
        subtitleLabel.font = .systemFont(ofSize: 13)
        subtitleLabel.textColor = .tertiaryLabel
        subtitleLabel.textAlignment = .center
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false

        emptyContainerView.addSubview(iconView)
        emptyContainerView.addSubview(titleLabel)
        emptyContainerView.addSubview(subtitleLabel)

        view.addSubview(emptyContainerView)

        NSLayoutConstraint.activate([
            emptyContainerView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            emptyContainerView.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -24),
            emptyContainerView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 32),
            emptyContainerView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -32),

            iconView.topAnchor.constraint(equalTo: emptyContainerView.topAnchor),
            iconView.centerXAnchor.constraint(equalTo: emptyContainerView.centerXAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 44),
            iconView.heightAnchor.constraint(equalToConstant: 44),

            titleLabel.topAnchor.constraint(equalTo: iconView.bottomAnchor, constant: 12),
            titleLabel.leadingAnchor.constraint(equalTo: emptyContainerView.leadingAnchor),
            titleLabel.trailingAnchor.constraint(equalTo: emptyContainerView.trailingAnchor),

            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 4),
            subtitleLabel.leadingAnchor.constraint(equalTo: emptyContainerView.leadingAnchor),
            subtitleLabel.trailingAnchor.constraint(equalTo: emptyContainerView.trailingAnchor),
            subtitleLabel.bottomAnchor.constraint(equalTo: emptyContainerView.bottomAnchor),
        ])
    }

    private func reloadData() {
        records = FeedbackDataStore.shared.loadRecords()
        emptyContainerView.isHidden = !records.isEmpty
        tableView.isHidden = records.isEmpty
        tableView.reloadData()
    }
}

// MARK: - UITableViewDataSource & UITableViewDelegate

extension FeedbackHistoryViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int {
        records.count
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(
            withIdentifier: FeedbackHistoryCell.reuseIdentifier,
            for: indexPath
        ) as? FeedbackHistoryCell else {
            return UITableViewCell()
        }

        let record = records[indexPath.row]
        cell.configure(
            with: record,
            timeText: dateFormatter.string(from: record.createdAt)
        )
        return cell
    }

    func tableView(
        _: UITableView,
        trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath
    ) -> UISwipeActionsConfiguration? {
        let record = records[indexPath.row]

        let deleteAction = UIContextualAction(style: .destructive, title: "删除") { [weak self] _, _, completion in
            guard let self else {
                completion(false)
                return
            }

            let alert = UIAlertController(
                title: "删除反馈记录",
                message: "确定要删除这条反馈记录吗？",
                preferredStyle: .alert
            )
            alert.addAction(
                UIAlertAction(title: "取消", style: .cancel) { _ in
                    completion(false)
                }
            )
            alert.addAction(
                UIAlertAction(title: "删除", style: .destructive) { _ in
                    FeedbackDataStore.shared.deleteRecord(id: record.id)
                    self.reloadData()
                    completion(true)
                }
            )
            self.present(alert, animated: true)
        }

        return UISwipeActionsConfiguration(actions: [deleteAction])
    }
}

// MARK: - 反馈记录单元格

private final class FeedbackHistoryCell: UITableViewCell {
    static let reuseIdentifier = "FeedbackHistoryCell"

    private let categoryLabel = UILabel()
    private let timeLabel = UILabel()
    private let contentLabel = UILabel()
    private let metaLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) 尚未实现")
    }

    private func setupUI() {
        selectionStyle = .none
        backgroundColor = SettingsStyle.cardBackgroundColor

        categoryLabel.font = .systemFont(ofSize: 12, weight: .medium)
        categoryLabel.textColor = AppTheme.primaryColor
        categoryLabel.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.12)
        categoryLabel.textAlignment = .center
        categoryLabel.layer.cornerRadius = 6
        categoryLabel.clipsToBounds = true
        categoryLabel.translatesAutoresizingMaskIntoConstraints = false

        timeLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        timeLabel.textColor = .secondaryLabel
        timeLabel.translatesAutoresizingMaskIntoConstraints = false

        contentLabel.font = .systemFont(ofSize: 15)
        contentLabel.textColor = .label
        contentLabel.numberOfLines = 0
        contentLabel.translatesAutoresizingMaskIntoConstraints = false

        metaLabel.font = .systemFont(ofSize: 12)
        metaLabel.textColor = .secondaryLabel
        metaLabel.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(categoryLabel)
        contentView.addSubview(timeLabel)
        contentView.addSubview(contentLabel)
        contentView.addSubview(metaLabel)

        NSLayoutConstraint.activate([
            categoryLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 14),
            categoryLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            categoryLabel.heightAnchor.constraint(equalToConstant: 22),

            timeLabel.centerYAnchor.constraint(equalTo: categoryLabel.centerYAnchor),
            timeLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),

            contentLabel.topAnchor.constraint(equalTo: categoryLabel.bottomAnchor, constant: 10),
            contentLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            contentLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),

            metaLabel.topAnchor.constraint(equalTo: contentLabel.bottomAnchor, constant: 8),
            metaLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            metaLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            metaLabel.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -14),
        ])
    }

    func configure(with record: FeedbackRecord, timeText: String) {
        categoryLabel.text = "  \(record.category)  "
        timeLabel.text = timeText
        contentLabel.text = record.content

        var metaParts: [String] = []
        if !record.imageFileNames.isEmpty {
            metaParts.append("附图 \(record.imageFileNames.count) 张")
        }
        if !record.contact.isEmpty {
            metaParts.append("联系方式：\(record.contact)")
        }
        if metaParts.isEmpty {
            metaParts.append("已保存至本地记录")
        }
        metaLabel.text = metaParts.joined(separator: " · ")
    }
}
