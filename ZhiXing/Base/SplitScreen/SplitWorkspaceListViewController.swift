//
//  SplitWorkspaceListViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import UIKit

/// 分屏工作台方案列表弹窗
/// 支持新建、一键切换、重命名、左滑删除（最多 8 组，适配浅色与深色模式）
final class SplitWorkspaceListViewController: UIViewController {
    var onSelectWorkspace: ((SplitWorkspaceItem) -> Void)?
    var onWorkspacesChanged: ((SplitWorkspaceItem) -> Void)?

    private var workspaces: [SplitWorkspaceItem] = []
    private var activeWorkspaceId: UUID

    private let tableView = UITableView(frame: .zero, style: .insetGrouped)

    init(activeWorkspaceId: UUID) {
        self.activeWorkspaceId = activeWorkspaceId
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = SettingsStyle.pageBackgroundColor
        setupNavigationBar()
        setupTableView()
        reloadData()
    }

    private func setupNavigationBar() {
        navigationItem.leftBarButtonItem = UIBarButtonItem(
            title: "关闭",
            style: .plain,
            target: self,
            action: #selector(closeTapped)
        )
        navigationItem.leftBarButtonItem?.tintColor = .secondaryLabel

        let addButton = UIBarButtonItem(
            image: UIImage(
                systemName: "plus",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)
            ),
            style: .plain,
            target: self,
            action: #selector(createWorkspaceTapped)
        )
        addButton.tintColor = AppTheme.primaryColor
        addButton.accessibilityLabel = "新建分屏方案"
        navigationItem.rightBarButtonItem = addButton
    }

    private func setupTableView() {
        tableView.backgroundColor = SettingsStyle.pageBackgroundColor
        tableView.separatorColor = SettingsStyle.separatorColor
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(SplitWorkspaceCell.self, forCellReuseIdentifier: SplitWorkspaceCell.reuseIdentifier)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    private func reloadData() {
        workspaces = SplitScreenStore.shared.loadWorkspaces()
        let active = SplitScreenStore.shared.activeWorkspace()
        activeWorkspaceId = active.id
        title = "分屏方案 (\(workspaces.count)/\(SplitScreenStore.maxWorkspaceCount))"
        navigationItem.rightBarButtonItem?.isEnabled = workspaces.count < SplitScreenStore.maxWorkspaceCount
        tableView.reloadData()
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
    }

    @objc private func createWorkspaceTapped() {
        guard workspaces.count < SplitScreenStore.maxWorkspaceCount else {
            let alert = UIAlertController(
                title: "已达上限",
                message: "最多可保存 \(SplitScreenStore.maxWorkspaceCount) 组分屏方案，可左滑删除不需要的方案。",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "知道了", style: .default))
            present(alert, animated: true)
            return
        }

        let alert = UIAlertController(
            title: "新建分屏方案",
            message: "给这组分屏起个名字，方便快速切换",
            preferredStyle: .alert
        )
        alert.addTextField { textField in
            textField.placeholder = "例如：查资料、写代码、双 AI 对比"
        }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(
            UIAlertAction(title: "创建并进入", style: .default) { [weak self] _ in
                guard let self else { return }
                let inputName = alert.textFields?.first?.text
                if let created = SplitScreenStore.shared.createWorkspace(name: inputName) {
                    self.dismiss(animated: true) {
                        self.onSelectWorkspace?(created)
                    }
                }
            }
        )
        present(alert, animated: true)
    }

    private func presentRenameAlert(for item: SplitWorkspaceItem) {
        let alert = UIAlertController(title: "重命名分屏方案", message: nil, preferredStyle: .alert)
        alert.addTextField { textField in
            textField.text = item.name
            textField.placeholder = "输入方案名称"
        }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(
            UIAlertAction(title: "保存", style: .default) { [weak self] _ in
                guard let self, let name = alert.textFields?.first?.text else { return }
                SplitScreenStore.shared.renameWorkspace(id: item.id, newName: name)
                self.reloadData()
                self.onWorkspacesChanged?(SplitScreenStore.shared.activeWorkspace())
            }
        )
        present(alert, animated: true)
    }
}

// MARK: - UITableViewDataSource & UITableViewDelegate

extension SplitWorkspaceListViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int {
        workspaces.count
    }

    func tableView(_: UITableView, titleForFooterInSection _: Int) -> String? {
        "点击方案即可一键切换，左滑可重命名或删除（至少保留 1 组）。"
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(
            withIdentifier: SplitWorkspaceCell.reuseIdentifier,
            for: indexPath
        ) as? SplitWorkspaceCell else {
            return UITableViewCell()
        }
        let item = workspaces[indexPath.row]
        cell.configure(with: item, isActive: item.id == activeWorkspaceId)
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let selected = workspaces[indexPath.row]
        SplitScreenStore.shared.setActiveWorkspaceId(selected.id)
        dismiss(animated: true) { [weak self] in
            self?.onSelectWorkspace?(selected)
        }
    }

    func tableView(
        _: UITableView,
        trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath
    ) -> UISwipeActionsConfiguration? {
        let item = workspaces[indexPath.row]
        var actions: [UIContextualAction] = []

        if workspaces.count > 1 {
            let deleteAction = UIContextualAction(style: .destructive, title: "删除") { [weak self] _, _, done in
                guard let self else {
                    done(false)
                    return
                }
                SplitScreenStore.shared.deleteWorkspace(id: item.id)
                self.reloadData()
                self.onWorkspacesChanged?(SplitScreenStore.shared.activeWorkspace())
                done(true)
            }
            actions.append(deleteAction)
        }

        let renameAction = UIContextualAction(style: .normal, title: "重命名") { [weak self] _, _, done in
            self?.presentRenameAlert(for: item)
            done(true)
        }
        renameAction.backgroundColor = .systemIndigo
        actions.append(renameAction)

        let config = UISwipeActionsConfiguration(actions: actions)
        config.performsFirstActionWithFullSwipe = false
        return config
    }
}

// MARK: - 方案列表 Cell

private final class SplitWorkspaceCell: UITableViewCell {
    static let reuseIdentifier = "SplitWorkspaceCell"

    private let nameLabel = UILabel()
    private let activeBadgeLabel = UILabel()
    private let ratioLabel = UILabel()
    private let summaryLabel = UILabel()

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

        nameLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        nameLabel.textColor = .label
        nameLabel.translatesAutoresizingMaskIntoConstraints = false

        activeBadgeLabel.text = " 当前 "
        activeBadgeLabel.font = .systemFont(ofSize: 10, weight: .semibold)
        activeBadgeLabel.textColor = AppTheme.primaryColor
        activeBadgeLabel.backgroundColor = TodoSemanticColors.primarySoftBackground
        activeBadgeLabel.layer.cornerRadius = 5
        activeBadgeLabel.clipsToBounds = true
        activeBadgeLabel.translatesAutoresizingMaskIntoConstraints = false

        ratioLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        ratioLabel.textColor = .tertiaryLabel
        ratioLabel.translatesAutoresizingMaskIntoConstraints = false

        summaryLabel.font = .systemFont(ofSize: 12)
        summaryLabel.textColor = .secondaryLabel
        summaryLabel.numberOfLines = 1
        summaryLabel.lineBreakMode = .byTruncatingTail
        summaryLabel.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(nameLabel)
        contentView.addSubview(activeBadgeLabel)
        contentView.addSubview(ratioLabel)
        contentView.addSubview(summaryLabel)

        NSLayoutConstraint.activate([
            nameLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 11),
            nameLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),

            activeBadgeLabel.leadingAnchor.constraint(equalTo: nameLabel.trailingAnchor, constant: 6),
            activeBadgeLabel.centerYAnchor.constraint(equalTo: nameLabel.centerYAnchor),
            activeBadgeLabel.heightAnchor.constraint(equalToConstant: 18),

            ratioLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            ratioLabel.centerYAnchor.constraint(equalTo: nameLabel.centerYAnchor),
            ratioLabel.leadingAnchor.constraint(greaterThanOrEqualTo: activeBadgeLabel.trailingAnchor, constant: 8),

            summaryLabel.topAnchor.constraint(equalTo: nameLabel.bottomAnchor, constant: 5),
            summaryLabel.leadingAnchor.constraint(equalTo: nameLabel.leadingAnchor),
            summaryLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            summaryLabel.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -11),
        ])
    }

    func configure(with item: SplitWorkspaceItem, isActive: Bool) {
        nameLabel.text = item.name
        activeBadgeLabel.isHidden = !isActive

        let pPct = Int(round(item.state.splitRatio * 100))
        ratioLabel.text = "\(pPct):\(100 - pPct)"

        let primaryDesc = "[\(item.state.primarySource.badgeText)] \(item.state.primarySource.displayTitle)"
        let secondaryDesc = "[\(item.state.secondarySource.badgeText)] \(item.state.secondarySource.displayTitle)"
        summaryLabel.text = "\(primaryDesc)  ⇄  \(secondaryDesc)"
    }
}
