//
//  WebsiteGroupSelectionViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/9.
//

import UIKit

/// 网址分组选择页面
/// 用于创建分组并为网址选择所属分组
final class WebsiteGroupSelectionViewController: UIViewController {
    // MARK: - 数据

    /// 默认分组名称
    private let defaultGroupName = "默认分组"

    /// 当前已有的分组名称
    private var groupNames: [String] {
        WebsiteDataStore.shared.groupNames
    }

    /// 当前可以选择的自定义分组
    private var selectableGroupNames: [String] {
        groupNames.filter { $0 != defaultGroupName }
    }

    /// 当前已经选中的分组名称
    var selectedGroupName: String?

    /// 选中的分组名称回调
    var onGroupSelected: ((String?) -> Void)?

    // MARK: - 页面组件

    /// 分组列表
    private let tableView = UITableView(
        frame: .zero,
        style: .insetGrouped
    )

    /// 空状态提示
    private let emptyTitleLabel = UILabel()

    /// 空状态说明
    private let emptyDescriptionLabel = UILabel()

    /// 空状态提示容器
    private var emptyStateContainerView: UIView?

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()

        setupView()
        setupNavigationBar()
        setupUI()
        updateEmptyState()
    }

    // MARK: - 页面初始化

    /// 设置页面基础外观
    private func setupView() {
        view.backgroundColor = SettingsStyle.pageBackgroundColor
    }

    /// 设置导航栏
    private func setupNavigationBar() {
        setupCustomNavigationBar(title: "选择分组")

        // 右上角添加按钮
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .add,
            target: self,
            action: #selector(createGroup)
        )
    }

    // MARK: - 页面布局

    /// 创建页面整体布局
    private func setupUI() {
        setupTableView()
        setupEmptyState()
    }

    /// 创建分组列表
    private func setupTableView() {
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.backgroundColor = .clear
        tableView.separatorStyle = .singleLine
        tableView.rowHeight = 56
        tableView.dataSource = self
        tableView.delegate = self

        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.topAnchor
            ),
            tableView.leadingAnchor.constraint(
                equalTo: view.leadingAnchor
            ),
            tableView.trailingAnchor.constraint(
                equalTo: view.trailingAnchor
            ),
            tableView.bottomAnchor.constraint(
                equalTo: view.bottomAnchor
            )
        ])
    }

    /// 创建没有分组时的空状态
    private func setupEmptyState() {
        let emptyContainerView = UIView()
        emptyContainerView.translatesAutoresizingMaskIntoConstraints = false
        emptyContainerView.backgroundColor = .clear

        emptyTitleLabel.text = "暂无分组"
        emptyTitleLabel.font = .systemFont(
            ofSize: 16,
            weight: .medium
        )
        emptyTitleLabel.textColor = .secondaryLabel
        emptyTitleLabel.textAlignment = .center

        emptyDescriptionLabel.text = "点击右上角的加号创建分组"
        emptyDescriptionLabel.font = .systemFont(ofSize: 13)
        emptyDescriptionLabel.textColor = .tertiaryLabel
        emptyDescriptionLabel.textAlignment = .center

        let stackView = UIStackView(
            arrangedSubviews: [
                emptyTitleLabel,
                emptyDescriptionLabel
            ]
        )

        stackView.axis = .vertical
        stackView.alignment = .center
        stackView.spacing = 10
        stackView.translatesAutoresizingMaskIntoConstraints = false

        emptyContainerView.addSubview(stackView)
        view.addSubview(emptyContainerView)

        NSLayoutConstraint.activate([
            emptyContainerView.centerXAnchor.constraint(
                equalTo: view.centerXAnchor
            ),
            emptyContainerView.centerYAnchor.constraint(
                equalTo: view.centerYAnchor,
                constant: -20
            ),
            emptyContainerView.leadingAnchor.constraint(
                greaterThanOrEqualTo: view.leadingAnchor,
                constant: 20
            ),
            emptyContainerView.trailingAnchor.constraint(
                lessThanOrEqualTo: view.trailingAnchor,
                constant: -20
            ),
            stackView.centerXAnchor.constraint(
                equalTo: emptyContainerView.centerXAnchor
            ),
            stackView.topAnchor.constraint(
                equalTo: emptyContainerView.topAnchor
            ),
            stackView.bottomAnchor.constraint(
                equalTo: emptyContainerView.bottomAnchor
            )
        ])

        emptyStateContainerView = emptyContainerView
    }

    // MARK: - 空状态

    /// 根据分组数量显示或隐藏空状态
    private func updateEmptyState() {
        emptyStateContainerView?.isHidden = !selectableGroupNames.isEmpty
    }

    /// 刷新分组列表
    private func refreshGroupList() {
        tableView.reloadData()
        updateEmptyState()
    }

    // MARK: - 分组名称检查

    /// 检查分组名称是否重复
    private func isDuplicateGroupName(
        _ name: String,
        excluding oldName: String? = nil
    ) -> Bool {
        let normalizedName = name.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        if normalizedName.localizedCaseInsensitiveCompare(
            defaultGroupName
        ) == .orderedSame {
            return true
        }

        return groupNames.contains { existingName in
            if let oldName,
               existingName == oldName
            {
                return false
            }

            return existingName.localizedCaseInsensitiveCompare(
                normalizedName
            ) == .orderedSame
        }
    }

    /// 提示分组名称重复
    private func showDuplicateGroupAlert() {
        let alert = UIAlertController(
            title: "分组名称已存在",
            message: "请使用其他分组名称",
            preferredStyle: .alert
        )

        alert.addAction(
            UIAlertAction(title: "知道了", style: .default)
        )

        present(alert, animated: true)
    }

    // MARK: - 新建分组

    /// 弹出新建分组输入框
    @objc private func createGroup() {
        let alert = UIAlertController(
            title: "新建分组",
            message: "请输入分组名称",
            preferredStyle: .alert
        )

        alert.addTextField { textField in
            textField.placeholder = "分组名称"
            textField.clearButtonMode = .whileEditing
            textField.autocapitalizationType = .words
        }

        alert.addAction(
            UIAlertAction(title: "取消", style: .cancel)
        )

        alert.addAction(
            UIAlertAction(title: "创建", style: .default) { [weak self, weak alert] _ in
                guard
                    let self,
                    let name = alert?.textFields?.first?.text?
                        .trimmingCharacters(in: .whitespacesAndNewlines),
                    !name.isEmpty
                else {
                    return
                }

                guard !self.isDuplicateGroupName(name) else {
                    self.showDuplicateGroupAlert()
                    return
                }

                WebsiteDataStore.shared.groupNames.append(name)

                self.refreshGroupList()
            }
        )

        present(alert, animated: true)
    }

    // MARK: - 修改分组

    /// 弹出修改分组输入框
    private func editGroup(oldName: String) {
        let alert = UIAlertController(
            title: "修改分组",
            message: "请输入新的分组名称",
            preferredStyle: .alert
        )

        alert.addTextField { textField in
            textField.text = oldName
            textField.clearButtonMode = .whileEditing
            textField.autocapitalizationType = .words
        }

        alert.addAction(
            UIAlertAction(title: "取消", style: .cancel)
        )

        alert.addAction(
            UIAlertAction(title: "保存", style: .default) { [weak self, weak alert] _ in
                guard
                    let self,
                    let newName = alert?.textFields?.first?.text?
                        .trimmingCharacters(in: .whitespacesAndNewlines),
                    !newName.isEmpty
                else {
                    return
                }

                if newName == oldName {
                    return
                }

                guard !self.isDuplicateGroupName(
                    newName,
                    excluding: oldName
                ) else {
                    self.showDuplicateGroupAlert()
                    return
                }

                // 更新分组名称
                var names = WebsiteDataStore.shared.groupNames

                guard let index = names.firstIndex(of: oldName) else {
                    return
                }

                names[index] = newName
                WebsiteDataStore.shared.groupNames = names

                // 同步更新该分组下的网址
                var items = WebsiteDataStore.shared.websiteItems

                for index in items.indices {
                    if items[index].groupName == oldName {
                        items[index].groupName = newName
                    }
                }

                WebsiteDataStore.shared.websiteItems = items
                WebsiteDataStore.shared.saveWebsiteItems()

                // 如果当前选择的是这个分组，同步更新选择结果
                if self.selectedGroupName == oldName {
                    self.selectedGroupName = newName
                    self.onGroupSelected?(newName)
                }

                self.refreshGroupList()
            }
        )

        present(alert, animated: true)
    }

    // MARK: - 删除分组

    /// 删除分组
    private func deleteGroup(groupName: String) {
        let alert = UIAlertController(
            title: "删除分组",
            message: "确定要删除「\(groupName)」吗？",
            preferredStyle: .alert
        )

        alert.addAction(
            UIAlertAction(title: "取消", style: .cancel)
        )

        alert.addAction(
            UIAlertAction(title: "删除", style: .destructive) { [weak self] _ in
                self?.removeGroup(groupName: groupName)
            }
        )

        present(alert, animated: true)
    }

    /// 删除分组记录，并将原分组网址设为未分组
    private func removeGroup(groupName: String) {
        // 删除分组
        WebsiteDataStore.shared.groupNames.removeAll {
            $0 == groupName
        }

        // 将原分组下的网址设为未分组
        var items = WebsiteDataStore.shared.websiteItems

        for index in items.indices {
            if items[index].groupName == groupName {
                items[index].groupName = ""
            }
        }

        WebsiteDataStore.shared.websiteItems = items
        WebsiteDataStore.shared.saveWebsiteItems()

        // 如果删除的是当前选中的分组，通知上一个页面清除选择
        if selectedGroupName == groupName {
            selectedGroupName = nil
            onGroupSelected?(nil)
        }

        refreshGroupList()
    }
}

// MARK: - UITableViewDataSource

extension WebsiteGroupSelectionViewController: UITableViewDataSource {
    /// 返回分组数量
    func tableView(
        _ tableView: UITableView,
        numberOfRowsInSection section: Int
    ) -> Int {
        selectableGroupNames.count
    }

    /// 创建分组列表单元格
    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let cell = UITableViewCell(
            style: .default,
            reuseIdentifier: nil
        )

        let groupName = selectableGroupNames[indexPath.row]

        var configuration = cell.defaultContentConfiguration()
        configuration.text = groupName
        configuration.textProperties.font = .systemFont(ofSize: 15)
        configuration.textProperties.color = .label

        cell.contentConfiguration = configuration

        // 当前选中的分组显示勾选标记
        cell.accessoryType = groupName == selectedGroupName
            ? .checkmark
            : .none

        cell.tintColor = .systemBlue
        cell.backgroundColor = .secondarySystemGroupedBackground

        return cell
    }
}

// MARK: - UITableViewDelegate

extension WebsiteGroupSelectionViewController: UITableViewDelegate {
    /// 选择一个分组并返回
    func tableView(
        _ tableView: UITableView,
        didSelectRowAt indexPath: IndexPath
    ) {
        let selectedGroup = selectableGroupNames[indexPath.row]

        selectedGroupName = selectedGroup
        onGroupSelected?(selectedGroup)

        navigationController?.popViewController(animated: true)
    }

    /// 设置分组左滑操作
    func tableView(
        _ tableView: UITableView,
        trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath
    ) -> UISwipeActionsConfiguration? {
        let groupName = selectableGroupNames[indexPath.row]

        // 修改操作
        let editAction = UIContextualAction(
            style: .normal,
            title: "修改"
        ) { [weak self] _, _, completion in
            self?.editGroup(oldName: groupName)
            completion(true)
        }

        editAction.backgroundColor = .systemBlue

        // 删除操作
        let deleteAction = UIContextualAction(
            style: .destructive,
            title: "删除"
        ) { [weak self] _, _, completion in
            self?.deleteGroup(groupName: groupName)
            completion(true)
        }

        deleteAction.backgroundColor = .systemRed

        let configuration = UISwipeActionsConfiguration(
            actions: [
                deleteAction,
                editAction
            ]
        )

        configuration.performsFirstActionWithFullSwipe = false

        return configuration
    }
}
