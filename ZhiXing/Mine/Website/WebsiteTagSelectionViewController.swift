//
//  WebsiteTagSelectionViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/9.
//

import UIKit

/// 网址标签选择页面
/// 用于创建标签并为网址关联多个标签
final class WebsiteTagSelectionViewController: UIViewController {
    // MARK: - 数据

    /// 当前已有的标签名称
    private var tagNames: [String] {
        WebsiteDataStore.shared.tagNames
    }

    /// 当前已经选中的标签名称
    var selectedTagNames: Set<String> = []

    /// 将选中的标签名称传回上一个页面
    var onTagsSelected: (([String]) -> Void)?

    // MARK: - 页面组件

    /// 标签列表
    private let tableView = UITableView(
        frame: .zero,
        style: .insetGrouped
    )

    /// 空状态提示
    private let emptyTitleLabel = UILabel()

    /// 空状态说明
    private let emptyDescriptionLabel = UILabel()

    /// 空状态容器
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
        setupCustomNavigationBar(title: "选择标签")

        // 添加创建标签按钮
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .add,
            target: self,
            action: #selector(createTag)
        )

        // 添加完成按钮
        navigationItem.leftBarButtonItem = UIBarButtonItem(
            title: "完成",
            style: .done,
            target: self,
            action: #selector(finishSelection)
        )
    }

    // MARK: - 页面布局

    /// 创建页面整体布局
    private func setupUI() {
        setupTableView()
        setupEmptyState()
    }

    /// 创建标签列表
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

    /// 创建没有标签时的空状态
    private func setupEmptyState() {
        emptyTitleLabel.text = "暂无标签"
        emptyTitleLabel.font = .systemFont(
            ofSize: 16,
            weight: .medium
        )
        emptyTitleLabel.textColor = .secondaryLabel
        emptyTitleLabel.textAlignment = .center

        emptyDescriptionLabel.text = "点击右上角的加号创建标签"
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

        view.addSubview(stackView)

        NSLayoutConstraint.activate([
            stackView.centerXAnchor.constraint(
                equalTo: view.centerXAnchor
            ),
            stackView.centerYAnchor.constraint(
                equalTo: view.centerYAnchor,
                constant: -20
            ),
            stackView.leadingAnchor.constraint(
                greaterThanOrEqualTo: view.leadingAnchor,
                constant: 20
            ),
            stackView.trailingAnchor.constraint(
                lessThanOrEqualTo: view.trailingAnchor,
                constant: -20
            )
        ])

        emptyStateContainerView = stackView
    }

    // MARK: - 空状态

    /// 根据标签数量显示或隐藏空状态
    private func updateEmptyState() {
        emptyStateContainerView?.isHidden = !tagNames.isEmpty
    }

    // MARK: - 标签名称检查

    /// 判断标签名称是否已经存在
    private func isTagNameDuplicate(
        _ name: String,
        excluding oldName: String? = nil
    ) -> Bool {
        let normalizedName = name
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        return tagNames.contains { existingName in
            let normalizedExistingName = existingName
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased()

            if let oldName {
                let normalizedOldName = oldName
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                    .lowercased()

                if normalizedExistingName == normalizedOldName {
                    return false
                }
            }

            return normalizedExistingName == normalizedName
        }
    }

    /// 提示标签名称重复
    private func showDuplicateTagAlert() {
        let alert = UIAlertController(
            title: "标签已存在",
            message: "请使用其他标签名称",
            preferredStyle: .alert
        )

        alert.addAction(
            UIAlertAction(title: "知道了", style: .default)
        )

        present(alert, animated: true)
    }

    // MARK: - 新建标签

    /// 弹出新建标签输入框
    @objc private func createTag() {
        let alert = UIAlertController(
            title: "新建标签",
            message: "请输入标签名称",
            preferredStyle: .alert
        )

        alert.addTextField { textField in
            textField.placeholder = "标签名称"
            textField.clearButtonMode = .whileEditing
            textField.autocapitalizationType = .words
        }

        alert.addAction(
            UIAlertAction(title: "取消", style: .cancel)
        )

        alert.addAction(
            UIAlertAction(title: "创建", style: .default) { [weak self, weak alert] _ in
                guard let self,
                      let name = alert?.textFields?.first?.text?
                          .trimmingCharacters(in: .whitespacesAndNewlines),
                      !name.isEmpty
                else {
                    return
                }

                guard !self.isTagNameDuplicate(name) else {
                    self.showDuplicateTagAlert()
                    return
                }

                // 保存新标签
                WebsiteDataStore.shared.tagNames.append(name)

                // 刷新列表
                self.tableView.reloadData()
                self.updateEmptyState()
            }
        )

        present(alert, animated: true)
    }

    // MARK: - 修改标签

    /// 弹出修改标签名称输入框
    private func editTag(oldName: String) {
        let alert = UIAlertController(
            title: "修改标签",
            message: "请输入新的标签名称",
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
                guard let self,
                      let newName = alert?.textFields?.first?.text?
                          .trimmingCharacters(in: .whitespacesAndNewlines),
                      !newName.isEmpty
                else {
                    return
                }

                // 名称没有变化时不需要处理
                if newName == oldName {
                    return
                }

                // 检查新名称是否与其他标签重复
                guard !self.isTagNameDuplicate(
                    newName,
                    excluding: oldName
                ) else {
                    self.showDuplicateTagAlert()
                    return
                }

                // 更新标签列表
                if let index = WebsiteDataStore.shared.tagNames.firstIndex(
                    of: oldName
                ) {
                    WebsiteDataStore.shared.tagNames[index] = newName
                }

                // 同步更新所有关联该标签的网址
                var websites = WebsiteDataStore.shared.websiteItems

                for index in websites.indices {
                    websites[index].tags = websites[index].tags.map {
                        $0 == oldName ? newName : $0
                    }
                }

                WebsiteDataStore.shared.websiteItems = websites
                WebsiteDataStore.shared.saveWebsiteItems()

                // 保留原有选中状态
                if self.selectedTagNames.contains(oldName) {
                    self.selectedTagNames.remove(oldName)
                    self.selectedTagNames.insert(newName)
                }

                self.tableView.reloadData()
                self.updateEmptyState()
            }
        )

        present(alert, animated: true)
    }

    // MARK: - 删除标签

    /// 确认删除标签
    private func confirmDeleteTag(_ tagName: String) {
        let alert = UIAlertController(
            title: "删除标签",
            message: "确定删除「\(tagName)」吗？删除后，所有关联网址也会移除这个标签",
            preferredStyle: .alert
        )

        alert.addAction(
            UIAlertAction(title: "取消", style: .cancel)
        )

        alert.addAction(
            UIAlertAction(title: "删除", style: .destructive) { [weak self] _ in
                self?.deleteTag(tagName)
            }
        )

        present(alert, animated: true)
    }

    /// 删除标签并清除网址中的关联
    private func deleteTag(_ tagName: String) {
        // 从标签列表中删除
        WebsiteDataStore.shared.tagNames.removeAll {
            $0 == tagName
        }

        // 从所有网址中移除该标签
        var websites = WebsiteDataStore.shared.websiteItems

        for index in websites.indices {
            websites[index].tags.removeAll {
                $0 == tagName
            }
        }

        WebsiteDataStore.shared.websiteItems = websites
        WebsiteDataStore.shared.saveWebsiteItems()

        // 取消当前页面中的选中状态
        selectedTagNames.remove(tagName)

        // 刷新页面
        tableView.reloadData()
        updateEmptyState()
    }

    // MARK: - 完成选择

    /// 返回选中的多个标签
    @objc private func finishSelection() {
        // 按照标签列表原有顺序整理选中结果
        let selectedTags = tagNames.filter {
            selectedTagNames.contains($0)
        }

        // 将选中的标签传回添加网址页面
        onTagsSelected?(selectedTags)

        // 返回添加网址页面
        navigationController?.popViewController(animated: true)
    }
}

// MARK: - UITableViewDataSource

extension WebsiteTagSelectionViewController: UITableViewDataSource {
    /// 返回标签数量
    func tableView(
        _ tableView: UITableView,
        numberOfRowsInSection section: Int
    ) -> Int {
        tagNames.count
    }

    /// 创建标签列表单元格
    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let cell = UITableViewCell(
            style: .default,
            reuseIdentifier: nil
        )

        let tagName = tagNames[indexPath.row]

        var configuration = cell.defaultContentConfiguration()
        configuration.text = tagName
        configuration.textProperties.font = .systemFont(ofSize: 15)
        configuration.textProperties.color = .label

        cell.contentConfiguration = configuration
        cell.backgroundColor = .secondarySystemGroupedBackground

        // 根据选中状态显示勾选标记
        cell.accessoryType = selectedTagNames.contains(tagName)
            ? .checkmark
            : .none

        return cell
    }
}

// MARK: - UITableViewDelegate

extension WebsiteTagSelectionViewController: UITableViewDelegate {
    /// 点击标签切换选中状态，支持多选
    func tableView(
        _ tableView: UITableView,
        didSelectRowAt indexPath: IndexPath
    ) {
        tableView.deselectRow(at: indexPath, animated: true)

        let selectedTag = tagNames[indexPath.row]

        // 已选中的标签再次点击时取消选择
        if selectedTagNames.contains(selectedTag) {
            selectedTagNames.remove(selectedTag)
        } else {
            selectedTagNames.insert(selectedTag)
        }

        // 刷新当前行的勾选状态
        tableView.reloadRows(
            at: [indexPath],
            with: .automatic
        )
    }

    /// 标签向左滑动显示修改和删除
    func tableView(
        _ tableView: UITableView,
        trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath
    ) -> UISwipeActionsConfiguration? {
        let tagName = tagNames[indexPath.row]

        // 删除按钮
        let deleteAction = UIContextualAction(
            style: .normal,
            title: "删除"
        ) { [weak self] _, _, completionHandler in
            self?.confirmDeleteTag(tagName)
            completionHandler(true)
        }

        deleteAction.backgroundColor = .systemRed

        // 修改按钮
        let editAction = UIContextualAction(
            style: .normal,
            title: "修改"
        ) { [weak self] _, _, completionHandler in
            self?.editTag(oldName: tagName)
            completionHandler(true)
        }

        editAction.backgroundColor = .systemBlue

        let configuration = UISwipeActionsConfiguration(
            actions: [deleteAction, editAction]
        )

        configuration.performsFirstActionWithFullSwipe = false

        return configuration
    }
}
