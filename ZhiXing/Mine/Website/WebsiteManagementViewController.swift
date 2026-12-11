//
//  WebsiteManagementViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/9.
//

import UIKit
import UniformTypeIdentifiers

/// 网址管理页面
/// 统一管理网址、收藏、分组和标签
final class WebsiteManagementViewController: UIViewController {
    // MARK: - 页面组件

    /// 页面滚动容器
    private let scrollView = UIScrollView()

    /// 页面内容纵向排列容器
    private let contentStackView = UIStackView()

    /// 搜索框背景
    private let searchContainerView = UIView()

    /// 搜索输入框
    private let searchTextField = UITextField()

    /// 分类入口横向容器
    private let filterStackView = UIStackView()

    /// 分组筛选按钮自动换行容器
    private let groupFlowView = ManagementFilterFlowView()

    /// 标签筛选按钮自动换行容器
    private let tagFlowView = ManagementFilterFlowView()

    /// 当前分组筛选区域是否展开
    private var isGroupFilterExpanded = false

    /// 网址列表背景容器
    private let websiteListView = UIView()

    /// 页面底部添加网址按钮
    private let addWebsiteButton = UIButton(type: .system)

    /// 当前页面展示的网址数据
    private var websiteItems: [WebsiteItem] {
        WebsiteDataStore.shared.websiteItems
    }

    /// 当前选中的分组名称
    private var selectedGroupName: String?

    /// 当前选中的标签名称
    private var selectedTagName: String?

    /// 当前选中的网址分类
    private var selectedFilter = "全部"

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()

        setupView()
        setupNavigationBar()
        setupUI()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)

        navigationController?.setNavigationBarHidden(
            false,
            animated: animated
        )

        // 页面每次显示时刷新筛选按钮和网址列表
        updateGroupFilterButtons()
        updateTagFilterButtons()
        setupWebsiteListView()
    }

    // MARK: - 页面初始化

    /// 设置页面基础外观
    private func setupView() {
        view.backgroundColor = SettingsStyle.pageBackgroundColor
    }

    /// 设置系统导航栏
    private func setupNavigationBar() {
        navigationItem.largeTitleDisplayMode = .never

        setupCustomNavigationBar(
            title: "网址管理",
            rightActions: [
                NavigationAction(
                    imageName: "ellipsis",
                    accessibilityLabel: "更多操作",
                    action: { [weak self] in
                        self?.showImportExportMenu()
                    }
                ),
            ]
        )
    }

    /// 显示导入和导出菜单
    private func showImportExportMenu() {
        let alert = UIAlertController(
            title: nil,
            message: nil,
            preferredStyle: .actionSheet
        )

        // 导入
        alert.addAction(
            UIAlertAction(
                title: "导入",
                style: .default
            ) { [weak self] _ in
                self?.importWebsites()
            }
        )

        // 导出
        alert.addAction(
            UIAlertAction(
                title: "导出",
                style: .default
            ) { [weak self] _ in
                self?.exportWebsites()
            }
        )

        // 取消
        alert.addAction(
            UIAlertAction(
                title: "取消",
                style: .cancel
            )
        )

        // 兼容 iPad
        if let popover = alert.popoverPresentationController {
            popover.sourceView = view
            popover.sourceRect = CGRect(
                x: view.bounds.midX,
                y: 0,
                width: 0,
                height: 0
            )
            popover.permittedArrowDirections = [.up]
        }

        present(alert, animated: true)
    }

    /// 导入网址
    private func importWebsites() {
        let documentPicker = UIDocumentPickerViewController(
            forOpeningContentTypes: [.json],
            asCopy: true
        )

        documentPicker.delegate = self
        documentPicker.allowsMultipleSelection = false

        present(documentPicker, animated: true)
    }

    // 导出网址

    /// 导出网址管理数据
    private func exportWebsites() {
        let store = WebsiteDataStore.shared

        // 检查是否存在可导出的数据
        guard !store.groupNames.isEmpty
            || !store.tagNames.isEmpty
            || !store.websiteItems.isEmpty
        else {
            let alert = UIAlertController(
                title: "无法导出",
                message: "当前没有可导出的数据",
                preferredStyle: .alert
            )

            alert.addAction(
                UIAlertAction(title: "确定", style: .default)
            )

            present(alert, animated: true)
            return
        }

        do {
            // 整理完整备份数据
            let backup = WebsiteBackup(
                version: 1,
                exportDate: Date(),
                groupNames: store.groupNames,
                tagNames: store.tagNames,
                websiteItems: store.websiteItems
            )

            // 编码为 JSON
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601

            let data = try encoder.encode(backup)

            // 生成文件名称
            let dateFormatter = DateFormatter()
            dateFormatter.dateFormat = "yyyyMMdd_HHmmss"

            let fileName = "知行完整备份_\(dateFormatter.string(from: Date())).json"

            // 写入临时文件
            let fileURL = FileManager.default.temporaryDirectory
                .appendingPathComponent(fileName)

            try data.write(to: fileURL, options: .atomic)

            // 弹出系统分享面板
            let activityController = UIActivityViewController(
                activityItems: [fileURL],
                applicationActivities: nil
            )

            // iPad 兼容
            if let popover = activityController.popoverPresentationController {
                popover.barButtonItem = navigationItem.rightBarButtonItem

                if popover.barButtonItem == nil {
                    popover.sourceView = view
                    popover.sourceRect = CGRect(
                        x: view.bounds.midX,
                        y: 0,
                        width: 0,
                        height: 0
                    )
                }
            }

            present(activityController, animated: true)

        } catch {
            let alert = UIAlertController(
                title: "导出失败",
                message: error.localizedDescription,
                preferredStyle: .alert
            )

            alert.addAction(
                UIAlertAction(title: "确定", style: .default)
            )

            present(alert, animated: true)
        }
    }

    // MARK: - 页面布局

    /// 创建页面整体布局
    private func setupUI() {
        setupAddWebsiteButton()
        setupScrollView()
        setupContentStackView()
        setupSearchView()
        setupFilterView()
        setupGroupFilterView()
        setupTagFilterView()
        setupWebsiteListView()
    }

    /// 创建页面滚动区域
    private func setupScrollView() {
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.keyboardDismissMode = .onDrag

        view.addSubview(scrollView)

        NSLayoutConstraint.activate([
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
                equalTo: addWebsiteButton.topAnchor,
                constant: -12
            ),
        ])
    }

    /// 创建页面内容纵向容器
    private func setupContentStackView() {
        contentStackView.axis = .vertical
        contentStackView.spacing = 20
        contentStackView.alignment = .fill
        contentStackView.translatesAutoresizingMaskIntoConstraints = false

        scrollView.addSubview(contentStackView)

        NSLayoutConstraint.activate([
            contentStackView.topAnchor.constraint(
                equalTo: scrollView.contentLayoutGuide.topAnchor,
                constant: 20
            ),
            contentStackView.leadingAnchor.constraint(
                equalTo: scrollView.contentLayoutGuide.leadingAnchor,
                constant: 20
            ),
            contentStackView.trailingAnchor.constraint(
                equalTo: scrollView.contentLayoutGuide.trailingAnchor,
                constant: -20
            ),
            contentStackView.bottomAnchor.constraint(
                equalTo: scrollView.contentLayoutGuide.bottomAnchor,
                constant: -20
            ),
            contentStackView.widthAnchor.constraint(
                equalTo: scrollView.frameLayoutGuide.widthAnchor,
                constant: -40
            ),
        ])
    }

    // MARK: - 搜索区域

    /// 创建网址搜索框
    private func setupSearchView() {
        searchContainerView.backgroundColor = .secondarySystemGroupedBackground
        searchContainerView.layer.cornerRadius = 12
        searchContainerView.translatesAutoresizingMaskIntoConstraints = false

        let searchImageView = UIImageView(
            image: UIImage(systemName: "magnifyingglass")
        )
        searchImageView.tintColor = .secondaryLabel
        searchImageView.contentMode = .scaleAspectFit
        searchImageView.translatesAutoresizingMaskIntoConstraints = false

        searchTextField.placeholder = "搜索网址名称或网址"
        searchTextField.font = .systemFont(ofSize: 15)
        searchTextField.textColor = .label
        searchTextField.borderStyle = .none
        searchTextField.clearButtonMode = .whileEditing
        searchTextField.translatesAutoresizingMaskIntoConstraints = false

        searchTextField.addTarget(
            self,
            action: #selector(searchTextChanged),
            for: .editingChanged
        )

        searchContainerView.addSubview(searchImageView)
        searchContainerView.addSubview(searchTextField)

        NSLayoutConstraint.activate([
            searchContainerView.heightAnchor.constraint(equalToConstant: 48),

            searchImageView.leadingAnchor.constraint(
                equalTo: searchContainerView.leadingAnchor,
                constant: 15
            ),
            searchImageView.centerYAnchor.constraint(
                equalTo: searchContainerView.centerYAnchor
            ),
            searchImageView.widthAnchor.constraint(equalToConstant: 18),
            searchImageView.heightAnchor.constraint(equalToConstant: 18),

            searchTextField.leadingAnchor.constraint(
                equalTo: searchImageView.trailingAnchor,
                constant: 10
            ),
            searchTextField.trailingAnchor.constraint(
                equalTo: searchContainerView.trailingAnchor,
                constant: -15
            ),
            searchTextField.topAnchor.constraint(
                equalTo: searchContainerView.topAnchor
            ),
            searchTextField.bottomAnchor.constraint(
                equalTo: searchContainerView.bottomAnchor
            ),
        ])

        contentStackView.addArrangedSubview(searchContainerView)
    }

    /// 搜索内容发生变化
    @objc private func searchTextChanged() {
        setupWebsiteListView()
    }

    // MARK: - 分组筛选区域

    /// 创建分组筛选区域
    private func setupGroupFilterView() {
        groupFlowView.translatesAutoresizingMaskIntoConstraints = false
        groupFlowView.isHidden = true

        contentStackView.addArrangedSubview(groupFlowView)

        NSLayoutConstraint.activate([
            groupFlowView.widthAnchor.constraint(
                equalTo: contentStackView.widthAnchor
            ),
        ])

        updateGroupFilterButtons()
    }

    /// 获取有效分组
    private var validGroupNames: [String] {
        WebsiteDataStore.shared.groupNames.filter {
            !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && $0 != "默认分组"
        }
    }

    /// 获取有效标签
    private var validTagNames: [String] {
        WebsiteDataStore.shared.tagNames.filter {
            !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    /// 更新分组筛选按钮
    private func updateGroupFilterButtons() {
        groupFlowView.configure(
            titles: validGroupNames,
            selectedTitle: selectedGroupName
        ) { [weak self] groupName in
            guard let self else { return }

            // 点击分组后保持该分组为选中状态
            self.selectedGroupName = groupName

            self.updateGroupFilterButtons()
            self.setupWebsiteListView()
        }
    }

    // MARK: - 标签筛选区域

    /// 创建标签筛选区域
    private func setupTagFilterView() {
        tagFlowView.translatesAutoresizingMaskIntoConstraints = false
        tagFlowView.isHidden = true

        contentStackView.addArrangedSubview(tagFlowView)

        NSLayoutConstraint.activate([
            tagFlowView.widthAnchor.constraint(
                equalTo: contentStackView.widthAnchor
            ),
        ])

        updateTagFilterButtons()
    }

    /// 更新标签筛选按钮
    private func updateTagFilterButtons() {
        tagFlowView.configure(
            titles: validTagNames,
            selectedTitle: selectedTagName
        ) { [weak self] tagName in
            guard let self else { return }

            // 点击标签后保持该标签为选中状态
            self.selectedTagName = tagName

            self.updateTagFilterButtons()
            self.setupWebsiteListView()
        }
    }

    // MARK: - 分类区域

    /// 创建网址分类入口
    private func setupFilterView() {
        filterStackView.axis = .horizontal
        filterStackView.spacing = 8
        filterStackView.alignment = .center
        filterStackView.distribution = .fillEqually
        filterStackView.translatesAutoresizingMaskIntoConstraints = false

        let filters = ["全部", "分组", "标签", "收藏"]

        for title in filters {
            let filter = makeFilterButton(
                title: title,
                isSelected: title == selectedFilter
            )

            filter.addTarget(
                self,
                action: #selector(filterButtonTapped(_:)),
                for: .touchUpInside
            )

            filterStackView.addArrangedSubview(filter)
        }

        contentStackView.addArrangedSubview(filterStackView)
    }

    /// 创建分类按钮
    private func makeFilterButton(
        title: String,
        isSelected: Bool
    ) -> UIButton {
        let button = UIButton(type: .system)

        button.setTitle(title, for: .normal)
        button.titleLabel?.font = .systemFont(
            ofSize: 14,
            weight: isSelected ? .semibold : .regular
        )

        button.setTitleColor(
            isSelected ? AppTheme.primaryColor : .secondaryLabel,
            for: .normal
        )

        button.backgroundColor = isSelected
            ? AppTheme.primaryColor.withAlphaComponent(0.12)
            : .secondarySystemGroupedBackground

        button.layer.cornerRadius = 16
        button.contentEdgeInsets = UIEdgeInsets(
            top: 8,
            left: 10,
            bottom: 8,
            right: 10
        )

        return button
    }

    /// 点击网址分类按钮
    @objc private func filterButtonTapped(_ sender: UIButton) {
        guard let title = sender.currentTitle else {
            return
        }

        selectedFilter = title

        // 更新分类按钮样式
        for case let button as UIButton in filterStackView.arrangedSubviews {
            let isSelected = button.currentTitle == selectedFilter

            button.titleLabel?.font = .systemFont(
                ofSize: 14,
                weight: isSelected ? .semibold : .regular
            )

            button.setTitleColor(
                isSelected ? AppTheme.primaryColor : .secondaryLabel,
                for: .normal
            )

            button.backgroundColor = isSelected
                ? AppTheme.primaryColor.withAlphaComponent(0.12)
                : .secondarySystemGroupedBackground
        }

        // 点击分组
        if title == "分组" {
            selectedTagName = nil

            // 收起标签筛选区域
            tagFlowView.isHidden = true

            let groups = validGroupNames

            isGroupFilterExpanded = true
            groupFlowView.isHidden = false

            if groups.isEmpty {
                selectedGroupName = nil
            } else if selectedGroupName == nil
                || !groups.contains(selectedGroupName!)
            {
                selectedGroupName = groups.first
            }

            updateGroupFilterButtons()
            setupWebsiteListView()
            return
        }

        // 点击标签
        if title == "标签" {
            selectedGroupName = nil

            // 收起分组筛选区域
            isGroupFilterExpanded = false
            groupFlowView.isHidden = true

            // 展开标签筛选区域
            tagFlowView.isHidden = false

            // 默认选中第一个标签
            selectedTagName = validTagNames.first

            updateTagFilterButtons()
            setupWebsiteListView()
            return
        }

        // 点击全部或收藏
        selectedGroupName = nil
        selectedTagName = nil
        isGroupFilterExpanded = false
        groupFlowView.isHidden = true
        tagFlowView.isHidden = true

        setupWebsiteListView()
    }

    // MARK: - 创建分组和标签

    /// 显示创建分组输入框
    private func createGroup() {
        let alert = UIAlertController(
            title: "新建分组",
            message: "请输入分组名称",
            preferredStyle: .alert
        )

        alert.addTextField { textField in
            textField.placeholder = "分组名称"
            textField.clearButtonMode = .whileEditing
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

                // 检查分组名称是否重复
                let exists = self.validGroupNames.contains {
                    $0.caseInsensitiveCompare(name) == .orderedSame
                }

                guard !exists else {
                    self.showNameExistsAlert(message: "该分组名称已经存在")
                    return
                }

                WebsiteDataStore.shared.groupNames.append(name)

                self.selectedGroupName = name
                self.updateGroupFilterButtons()
                self.setupWebsiteListView()
            }
        )

        present(alert, animated: true)
    }

    /// 显示创建标签输入框
    private func createTag() {
        let alert = UIAlertController(
            title: "新建标签",
            message: "请输入标签名称",
            preferredStyle: .alert
        )

        alert.addTextField { textField in
            textField.placeholder = "标签名称"
            textField.clearButtonMode = .whileEditing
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

                // 检查标签名称是否重复
                let exists = self.validTagNames.contains {
                    $0.caseInsensitiveCompare(name) == .orderedSame
                }

                guard !exists else {
                    self.showNameExistsAlert(message: "该标签名称已经存在")
                    return
                }

                WebsiteDataStore.shared.tagNames.append(name)

                self.selectedTagName = name
                self.updateTagFilterButtons()
                self.setupWebsiteListView()
            }
        )

        present(alert, animated: true)
    }

    /// 显示名称重复提示
    private func showNameExistsAlert(message: String) {
        let alert = UIAlertController(
            title: "无法创建",
            message: message,
            preferredStyle: .alert
        )

        alert.addAction(
            UIAlertAction(title: "知道了", style: .default)
        )

        present(alert, animated: true)
    }

    /// 创建空状态操作按钮
    private func makeEmptyActionButton(
        title: String,
        action: Selector
    ) -> UIButton {
        var configuration = UIButton.Configuration.filled()

        configuration.title = title
        configuration.image = UIImage(systemName: "plus")
        configuration.imagePlacement = .leading
        configuration.imagePadding = 6
        configuration.baseBackgroundColor = AppTheme.primaryColor
        configuration.baseForegroundColor = .white
        configuration.cornerStyle = .medium

        let button = UIButton(configuration: configuration)
        button.titleLabel?.font = .systemFont(
            ofSize: 14,
            weight: .medium
        )

        button.addTarget(
            self,
            action: action,
            for: .touchUpInside
        )

        return button
    }

    /// 点击添加分组
    @objc private func addGroupFromEmptyState() {
        createGroup()
    }

    /// 点击添加标签
    @objc private func addTagFromEmptyState() {
        createTag()
    }

    // MARK: - 网址列表区域

    /// 设置网址列表区域
    private func setupWebsiteListView() {
        if websiteListView.superview == nil {
            websiteListView.translatesAutoresizingMaskIntoConstraints = false
            contentStackView.addArrangedSubview(websiteListView)
        }

        // 清除原来显示的列表内容
        for subview in websiteListView.subviews {
            subview.removeFromSuperview()
        }

        // 根据当前分类筛选网址
        var displayedWebsiteItems: [WebsiteItem]

        if selectedFilter == "收藏" {
            displayedWebsiteItems = websiteItems.filter {
                $0.isFavorite
            }
        } else {
            displayedWebsiteItems = websiteItems
        }

        // 根据选中的分组筛选
        if selectedFilter == "分组" {
            if let groupName = selectedGroupName {
                displayedWebsiteItems = displayedWebsiteItems.filter {
                    $0.groupName == groupName
                }
            } else {
                displayedWebsiteItems = []
            }
        }

        // 根据选中的标签筛选
        if selectedFilter == "标签" {
            if let tagName = selectedTagName {
                displayedWebsiteItems = displayedWebsiteItems.filter {
                    $0.tags.contains(tagName)
                }
            } else {
                displayedWebsiteItems = []
            }
        }

        // 根据搜索关键词进一步筛选
        let keyword = searchTextField.text?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        if !keyword.isEmpty {
            displayedWebsiteItems = displayedWebsiteItems.filter { website in
                website.name.localizedCaseInsensitiveContains(keyword)
                    || website.url.localizedCaseInsensitiveContains(keyword)
            }
        }

        // 没有网址时显示空状态
        guard !displayedWebsiteItems.isEmpty else {
            showEmptyState()
            return
        }

        // 创建垂直排列的网址列表
        let websiteRowsStackView = UIStackView()

        websiteRowsStackView.translatesAutoresizingMaskIntoConstraints = false
        websiteRowsStackView.axis = .vertical
        websiteRowsStackView.spacing = 10
        websiteRowsStackView.alignment = .fill
        websiteRowsStackView.distribution = .fill

        for website in displayedWebsiteItems {
            let rowView = WebsiteRowView(website: website)

            // 监听收藏状态变化
            rowView.onFavoriteTapped = { [weak self] websiteID in
                guard let self else { return }

                var items = WebsiteDataStore.shared.websiteItems

                guard let index = items.firstIndex(where: {
                    $0.id == websiteID
                }) else {
                    return
                }

                items[index].isFavorite.toggle()

                WebsiteDataStore.shared.websiteItems = items
                WebsiteDataStore.shared.saveWebsiteItems()

                self.setupWebsiteListView()
            }

            // 点击网址，进入 App 内网页访问页面
            rowView.onWebsiteTapped = { [weak self] in
                guard let self = self else { return }

                // 将当前网址数据转换为网页控制器需要的模型
                let webWebsite = Website(
                    name: website.name,
                    url: website.url
                )

                let viewController = WebViewController()
                viewController.website = webWebsite

                self.navigationController?.pushViewController(
                    viewController,
                    animated: true
                )
            }

            // 监听修改操作
            rowView.onEditTapped = { [weak self] websiteID in
                self?.openEditWebsitePage(websiteID: websiteID)
            }

            // 监听删除操作
            rowView.onDeleteTapped = { [weak self] websiteID in
                self?.confirmDeleteWebsite(websiteID: websiteID)
            }

            websiteRowsStackView.addArrangedSubview(rowView)
        }

        websiteListView.addSubview(websiteRowsStackView)

        NSLayoutConstraint.activate([
            websiteRowsStackView.topAnchor.constraint(
                equalTo: websiteListView.topAnchor
            ),
            websiteRowsStackView.leadingAnchor.constraint(
                equalTo: websiteListView.leadingAnchor
            ),
            websiteRowsStackView.trailingAnchor.constraint(
                equalTo: websiteListView.trailingAnchor
            ),
            websiteRowsStackView.bottomAnchor.constraint(
                equalTo: websiteListView.bottomAnchor
            ),
        ])

        AppFontManager.shared.apply(to: websiteListView)
    }

    /// 显示空状态
    private func showEmptyState() {
        let emptyStackView = UIStackView()
        emptyStackView.axis = .vertical
        emptyStackView.alignment = .center
        emptyStackView.spacing = 14
        emptyStackView.translatesAutoresizingMaskIntoConstraints = false

        let emptyLabel = UILabel()
        emptyLabel.font = .systemFont(ofSize: 14)
        emptyLabel.textColor = .secondaryLabel
        emptyLabel.textAlignment = .center
        emptyLabel.numberOfLines = 0

        var actionButton: UIButton?

        if selectedFilter == "收藏" {
            emptyLabel.text = "暂无收藏网址\n点击网址右侧的星标即可收藏"

        } else if selectedFilter == "标签",
                  validTagNames.isEmpty
        {
            emptyLabel.text = "暂无标签\n请先创建标签"
            actionButton = makeEmptyActionButton(
                title: "添加标签",
                action: #selector(addTagFromEmptyState)
            )

        } else if selectedFilter == "标签",
                  let tagName = selectedTagName
        {
            emptyLabel.text = "「\(tagName)」标签下暂无网址"

        } else if selectedFilter == "标签" {
            emptyLabel.text = "请选择标签查看网址"

        } else if selectedFilter == "分组",
                  validGroupNames.isEmpty
        {
            emptyLabel.text = "暂无分组\n请先创建分组"
            actionButton = makeEmptyActionButton(
                title: "添加分组",
                action: #selector(addGroupFromEmptyState)
            )

        } else if selectedFilter == "分组",
                  let groupName = selectedGroupName
        {
            emptyLabel.text = "「\(groupName)」分组暂无网址"

        } else {
            emptyLabel.text = "暂无网址\n点击下方「添加网址」按钮添加"
        }

        emptyStackView.addArrangedSubview(emptyLabel)

        if let actionButton {
            emptyStackView.addArrangedSubview(actionButton)
        }

        websiteListView.addSubview(emptyStackView)

        NSLayoutConstraint.activate([
            emptyStackView.topAnchor.constraint(
                equalTo: websiteListView.topAnchor,
                constant: 20
            ),
            emptyStackView.leadingAnchor.constraint(
                equalTo: websiteListView.leadingAnchor,
                constant: 10
            ),
            emptyStackView.trailingAnchor.constraint(
                equalTo: websiteListView.trailingAnchor,
                constant: -10
            ),
            emptyStackView.bottomAnchor.constraint(
                equalTo: websiteListView.bottomAnchor,
                constant: -20
            ),
            emptyStackView.heightAnchor.constraint(
                greaterThanOrEqualToConstant: 100
            ),
        ])
    }

    // MARK: - 添加网址按钮

    /// 创建页面底部添加网址按钮
    private func setupAddWebsiteButton() {
        var configuration = UIButton.Configuration.filled()

        configuration.title = "添加网址"
        configuration.image = UIImage(systemName: "plus")
        configuration.imagePlacement = .leading
        configuration.imagePadding = 8
        configuration.baseBackgroundColor = AppTheme.primaryColor
        configuration.baseForegroundColor = .white
        configuration.cornerStyle = .medium

        addWebsiteButton.configuration = configuration
        addWebsiteButton.titleLabel?.font = .systemFont(
            ofSize: 16,
            weight: .semibold
        )
        addWebsiteButton.translatesAutoresizingMaskIntoConstraints = false

        addWebsiteButton.addTarget(
            self,
            action: #selector(openAddWebsitePage),
            for: .touchUpInside
        )

        view.addSubview(addWebsiteButton)

        NSLayoutConstraint.activate([
            addWebsiteButton.leadingAnchor.constraint(
                equalTo: view.leadingAnchor,
                constant: 20
            ),
            addWebsiteButton.trailingAnchor.constraint(
                equalTo: view.trailingAnchor,
                constant: -20
            ),
            addWebsiteButton.bottomAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.bottomAnchor,
                constant: -12
            ),
            addWebsiteButton.heightAnchor.constraint(equalToConstant: 50),
        ])
    }

    // MARK: - 删除网址

    /// 显示删除确认弹窗
    private func confirmDeleteWebsite(websiteID: UUID) {
        let alert = UIAlertController(
            title: "删除网址",
            message: "确定要删除这个网址吗？删除后无法恢复",
            preferredStyle: .alert
        )

        alert.addAction(
            UIAlertAction(title: "取消", style: .cancel)
        )

        alert.addAction(
            UIAlertAction(title: "删除", style: .destructive) { [weak self] _ in
                self?.deleteWebsite(websiteID: websiteID)
            }
        )

        present(alert, animated: true)
    }

    /// 删除网址并保存数据
    private func deleteWebsite(websiteID: UUID) {
        var items = WebsiteDataStore.shared.websiteItems

        guard let index = items.firstIndex(where: {
            $0.id == websiteID
        }) else {
            return
        }

        items.remove(at: index)

        WebsiteDataStore.shared.websiteItems = items
        WebsiteDataStore.shared.saveWebsiteItems()

        setupWebsiteListView()
    }

    // MARK: - 页面跳转

    /// 打开编辑网址页面
    private func openEditWebsitePage(websiteID: UUID) {
        guard let website = WebsiteDataStore.shared.websiteItems.first(
            where: { $0.id == websiteID }
        ) else {
            return
        }

        let viewController = AddWebsiteViewController()
        viewController.configureForEditing(website)
        viewController.hidesBottomBarWhenPushed = true

        navigationController?.pushViewController(
            viewController,
            animated: true
        )
    }

    /// 打开添加网址页面
    @objc private func openAddWebsitePage() {
        let viewController = AddWebsiteViewController()
        viewController.hidesBottomBarWhenPushed = true

        navigationController?.pushViewController(
            viewController,
            animated: true
        )
    }
}

// MARK: - 分组和标签筛选按钮自动换行容器

private final class ManagementFilterFlowView: UIView {
    /// 筛选按钮
    private var buttons: [UIButton] = []

    /// 当前选中的名称
    private var selectedTitle: String?

    /// 点击回调
    private var onSelect: ((String) -> Void)?

    /// 按钮之间的水平间距
    private let horizontalSpacing: CGFloat = 10

    /// 按钮之间的垂直间距
    private let verticalSpacing: CGFloat = 10

    /// 按钮行高
    private let buttonHeight: CGFloat = 34

    /// 记录上一次布局宽度
    private var previousWidth: CGFloat = 0

    /// 配置筛选按钮
    func configure(
        titles: [String],
        selectedTitle: String?,
        onSelect: @escaping (String) -> Void
    ) {
        self.selectedTitle = selectedTitle
        self.onSelect = onSelect

        for button in buttons {
            button.removeFromSuperview()
        }

        buttons.removeAll()

        for title in titles {
            let button = UIButton(type: .system)

            button.setTitle(title, for: .normal)
            button.titleLabel?.font = .systemFont(
                ofSize: 13,
                weight: title == selectedTitle ? .semibold : .regular
            )

            button.setTitleColor(
                title == selectedTitle
                    ? AppTheme.primaryColor.withAlphaComponent(0.65)
                    : .secondaryLabel,
                for: .normal
            )

            button.backgroundColor = title == selectedTitle
                ? AppTheme.primaryColor.withAlphaComponent(0.07)
                : .secondarySystemGroupedBackground

            button.layer.cornerRadius = 12

            button.contentEdgeInsets = UIEdgeInsets(
                top: 7,
                left: 13,
                bottom: 7,
                right: 13
            )

            button.addAction(
                UIAction { [weak self] _ in
                    self?.onSelect?(title)
                },
                for: .touchUpInside
            )

            addSubview(button)
            buttons.append(button)
        }

        setNeedsLayout()
        invalidateIntrinsicContentSize()
    }

    /// 根据容器宽度自动计算高度
    override var intrinsicContentSize: CGSize {
        let width = bounds.width

        guard width > 0, !buttons.isEmpty else {
            return CGSize(
                width: UIView.noIntrinsicMetric,
                height: 0
            )
        }

        return CGSize(
            width: UIView.noIntrinsicMetric,
            height: calculateLayout(containerWidth: width).height
        )
    }

    /// 布局按钮并自动换行
    override func layoutSubviews() {
        super.layoutSubviews()

        guard bounds.width > 0 else {
            return
        }

        if abs(previousWidth - bounds.width) > 0.5 {
            previousWidth = bounds.width
            invalidateIntrinsicContentSize()
        }

        let result = calculateLayout(containerWidth: bounds.width)

        for (index, button) in buttons.enumerated() {
            guard index < result.frames.count else {
                continue
            }

            button.frame = result.frames[index]
        }
    }

    /// 计算按钮位置和容器高度
    private func calculateLayout(
        containerWidth: CGFloat
    ) -> (frames: [CGRect], height: CGFloat) {
        var frames: [CGRect] = []

        var currentX: CGFloat = 0
        var currentY: CGFloat = 0

        for button in buttons {
            let buttonSize = button.sizeThatFits(
                CGSize(
                    width: containerWidth,
                    height: buttonHeight
                )
            )

            let buttonWidth = buttonSize.width

            if currentX > 0,
               currentX + buttonWidth > containerWidth
            {
                currentX = 0
                currentY += buttonHeight + verticalSpacing
            }

            frames.append(
                CGRect(
                    x: currentX,
                    y: currentY,
                    width: buttonWidth,
                    height: buttonHeight
                )
            )

            currentX += buttonWidth + horizontalSpacing
        }

        let totalHeight = buttons.isEmpty
            ? 0
            : currentY + buttonHeight

        return (frames, totalHeight)
    }
}

// MARK: - 网址备份导入

extension WebsiteManagementViewController: UIDocumentPickerDelegate {
    /// 用户选择备份文件
    func documentPicker(
        _: UIDocumentPickerViewController,
        didPickDocumentsAt urls: [URL]
    ) {
        guard let fileURL = urls.first else {
            return
        }

        do {
            // 读取 JSON 文件
            let data = try Data(contentsOf: fileURL)

            // 解码备份数据
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601

            let backup = try decoder.decode(
                WebsiteBackup.self,
                from: data
            )

            // 检查备份版本
            guard backup.version == 1 else {
                showImportError(message: "不支持此备份文件版本")
                return
            }

            // 当前没有任何数据时，直接导入
            let store = WebsiteDataStore.shared

            // 判断当前是否有网址
            let hasExistingWebsites = !WebsiteDataStore.shared.websiteItems.isEmpty

            if hasExistingWebsites {
                // 已有数据，询问导入方式
                showImportModeAlert(backup: backup)
            } else {
                // 空列表，直接导入，不需要选择方式
                replaceWithImportedBackup(backup)
            }

        } catch {
            showImportError(
                message: "文件读取失败或备份格式不正确：\n\(error.localizedDescription)"
            )
        }
    }

    /// 用户取消选择文件
    func documentPickerWasCancelled(
        _: UIDocumentPickerViewController
    ) {
        // 用户取消，不做处理
    }

    /// 选择导入方式
    private func showImportModeAlert(backup: WebsiteBackup) {
        let alert = UIAlertController(
            title: "选择导入方式",
            message: """
            备份包含：
            \(backup.groupNames.count) 个分组
            \(backup.tagNames.count) 个标签
            \(backup.websiteItems.count) 个网址

            请选择如何处理当前数据。
            """,
            preferredStyle: .actionSheet
        )

        // 合并导入
        alert.addAction(
            UIAlertAction(
                title: "合并导入",
                style: .default
            ) { [weak self] _ in
                self?.mergeImportedBackup(backup)
            }
        )

        // 覆盖导入
        alert.addAction(
            UIAlertAction(
                title: "覆盖当前数据",
                style: .destructive
            ) { [weak self] _ in
                self?.confirmReplaceBackup(backup)
            }
        )

        alert.addAction(
            UIAlertAction(title: "取消", style: .cancel)
        )

        if let popover = alert.popoverPresentationController {
            popover.sourceView = view
            popover.sourceRect = CGRect(
                x: view.bounds.midX,
                y: view.bounds.midY,
                width: 0,
                height: 0
            )
        }

        present(alert, animated: true)
    }

    /// 确认覆盖当前数据
    private func confirmReplaceBackup(_ backup: WebsiteBackup) {
        let alert = UIAlertController(
            title: "确认覆盖？",
            message: "当前所有网址、分组和标签都将被备份数据替换，此操作无法自动撤销。",
            preferredStyle: .alert
        )

        alert.addAction(
            UIAlertAction(title: "取消", style: .cancel)
        )

        alert.addAction(
            UIAlertAction(
                title: "确认覆盖",
                style: .destructive
            ) { [weak self] _ in
                self?.replaceWithImportedBackup(backup)
            }
        )

        present(alert, animated: true)
    }

    /// 使用备份完整替换当前数据
    private func replaceWithImportedBackup(_ backup: WebsiteBackup) {
        let store = WebsiteDataStore.shared

        store.groupNames = backup.groupNames
        store.tagNames = backup.tagNames
        store.websiteItems = backup.websiteItems

        showImportSuccess(
            message: """
            备份恢复成功！

            分组：\(backup.groupNames.count) 个
            标签：\(backup.tagNames.count) 个
            网址：\(backup.websiteItems.count) 个
            """
        )
    }

    /// 合并导入备份
    private func mergeImportedBackup(_ backup: WebsiteBackup) {
        let store = WebsiteDataStore.shared

        // 合并分组，忽略名称重复的分组
        var groups = store.groupNames

        var existingGroups = Set(
            groups.map {
                $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            }
        )

        for group in backup.groupNames {
            let key = group
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased()

            if !key.isEmpty, existingGroups.insert(key).inserted {
                groups.append(group)
            }
        }

        // 合并标签，忽略名称重复的标签
        var tags = store.tagNames

        var existingTags = Set(
            tags.map {
                $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            }
        )

        for tag in backup.tagNames {
            let key = tag
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased()

            if !key.isEmpty, existingTags.insert(key).inserted {
                tags.append(tag)
            }
        }

        // 合并网址，重复网址或重复名称均跳过
        var websites = store.websiteItems

        var existingURLs = Set(
            websites.compactMap {
                normalizedWebsiteURL($0.url)
            }
        )

        var existingNames = Set(
            websites.map {
                $0.name
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                    .lowercased()
            }
        )

        var importedCount = 0

        for website in backup.websiteItems {
            let urlKey = normalizedWebsiteURL(website.url)
            let nameKey = website.name
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased()

            guard let urlKey,
                  !nameKey.isEmpty,
                  !existingURLs.contains(urlKey),
                  !existingNames.contains(nameKey),
                  !websites.contains(where: { $0.id == website.id })
            else {
                continue
            }

            websites.append(website)
            existingURLs.insert(urlKey)
            existingNames.insert(nameKey)
            importedCount += 1
        }

        // 更新本地数据
        store.groupNames = groups
        store.tagNames = tags
        store.websiteItems = websites

        showImportSuccess(
            message: """
            合并导入完成！

            新增网址：\(importedCount) 个
            当前分组：\(groups.count) 个
            当前标签：\(tags.count) 个

            重复的网址或名称已自动跳过。
            """
        )
    }

    /// 统一网址格式，用于重复判断
    private func normalizedWebsiteURL(_ value: String) -> String? {
        let trimmed = value.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        let hasScheme = trimmed.range(
            of: #"^[a-zA-Z][a-zA-Z0-9+.-]*://"#,
            options: .regularExpression
        ) != nil

        let input = hasScheme
            ? trimmed
            : "https://" + trimmed

        guard var components = URLComponents(string: input),
              let host = components.host
        else {
            return nil
        }

        components.scheme = components.scheme?.lowercased()
        components.host = host.lowercased()

        if components.scheme == "http",
           components.port == 80
        {
            components.port = nil
        } else if components.scheme == "https",
                  components.port == 443
        {
            components.port = nil
        }

        if components.path == "/" {
            components.path = ""
        }

        return components.string
    }

    /// 导入成功提示
    private func showImportSuccess(message: String) {
        // 重新构建网址列表，刷新页面
        setupWebsiteListView()

        let alert = UIAlertController(
            title: "导入成功",
            message: message,
            preferredStyle: .alert
        )

        alert.addAction(
            UIAlertAction(title: "确定", style: .default)
        )

        present(alert, animated: true)
    }

    /// 导入失败提示
    private func showImportError(message: String) {
        let alert = UIAlertController(
            title: "导入失败",
            message: message,
            preferredStyle: .alert
        )

        alert.addAction(
            UIAlertAction(title: "确定", style: .default)
        )

        present(alert, animated: true)
    }
}
