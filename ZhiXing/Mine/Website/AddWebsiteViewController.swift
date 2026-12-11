//
//  AddWebsiteViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/9.
//

import UIKit

/// 添加网址页面
/// 用于填写网址名称、网址链接、所属分组和关联标签
final class AddWebsiteViewController: UIViewController {
    // MARK: - 页面组件

    /// 页面滚动容器
    private let scrollView = UIScrollView()

    /// 页面内容纵向容器
    private let contentStackView = UIStackView()

    /// 网址名称输入框
    private let nameTextField = UITextField()

    /// 网址链接输入框
    private let urlTextField = UITextField()

    /// 所属分组显示区域
    private let groupButton = UIButton(type: .system)

    /// 标签选择区域
    private let tagButton = UIButton(type: .system)

    /// 是否收藏
    private let favoriteSwitch = UISwitch()

    /// 保存按钮
    private let saveButton = UIButton(type: .system)

    /// 当前选中的分组名称
    private var selectedGroupName: String?

    /// 当前选中的多个标签名称
    private var selectedTagNames: [String] = []

    /// 外部预填的网址链接（如扫码识别后快捷添加到网址管理）
    var prefilledURL: String?

    /// 当前正在编辑的网址
    /// nil 表示新增网址
    private var editingWebsite: WebsiteItem?

    /// 配置当前页面为编辑模式
    func configureForEditing(_ website: WebsiteItem) {
        editingWebsite = website
    }

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()

        // 设置页面基础外观
        setupView()

        // 设置导航栏
        setupNavigationBar()

        // 创建页面布局
        setupUI()
    }

    // MARK: - 页面初始化

    /// 设置页面基础外观
    private func setupView() {
        view.backgroundColor = SettingsStyle.pageBackgroundColor
    }

    /// 设置导航栏
    private func setupNavigationBar() {
        setupCustomNavigationBar(
            title: editingWebsite == nil
                ? "添加网址"
                : "编辑网址"
        )
    }

    // MARK: - 页面布局

    /// 创建页面整体布局
    private func setupUI() {
        setupSaveButton()
        setupScrollView()
        setupContentStackView()
        setupNameField()
        setupURLField()
        setupGroupField()
        setupTagField()
        setupFavoriteField()

        // 编辑模式下回填已有网址信息
        if let website = editingWebsite {
            nameTextField.text = website.name
            urlTextField.text = website.url

            selectedGroupName = website.groupName.isEmpty
                ? nil
                : website.groupName

            selectedTagNames = website.tags
            favoriteSwitch.isOn = website.isFavorite

            // 更新分组按钮文字
            groupButton.configuration?.title =
                website.groupName.isEmpty
                    ? "选择分组"
                    : website.groupName

            // 更新标签按钮文字
            tagButton.configuration?.title =
                website.tags.isEmpty
                    ? "选择标签"
                    : website.tags.joined(separator: "、")
        } else if let prefilledURL, !prefilledURL.isEmpty {
            urlTextField.text = prefilledURL
        }
    }

    /// 创建滚动区域
    private func setupScrollView() {
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.showsVerticalScrollIndicator = false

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
                equalTo: saveButton.topAnchor,
                constant: -12
            ),
        ])
    }

    /// 创建页面内容容器
    private func setupContentStackView() {
        contentStackView.axis = .vertical
        contentStackView.spacing = 22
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

    // MARK: - 网址名称

    /// 创建网址名称输入区域
    private func setupNameField() {
        let section = makeInputSection(
            title: "网址名称",
            placeholder: "请输入网址名称",
            textField: nameTextField
        )

        contentStackView.addArrangedSubview(section)
    }

    // MARK: - 网址链接

    /// 创建网址链接输入区域
    private func setupURLField() {
        let section = makeInputSection(
            title: "网址链接",
            placeholder: "请输入网址链接，例如 https://example.com",
            textField: urlTextField
        )

        urlTextField.keyboardType = .URL
        urlTextField.autocapitalizationType = .none
        urlTextField.autocorrectionType = .no

        contentStackView.addArrangedSubview(section)
    }

    // MARK: - 所属分组

    /// 创建所属分组选择区域
    private func setupGroupField() {
        let section = makeSelectionSection(
            title: "所属分组",
            placeholder: "选择分组",
            button: groupButton
        )

        // 点击分组入口，打开分组选择页面
        groupButton.addTarget(
            self,
            action: #selector(openGroupSelection),
            for: .touchUpInside
        )

        contentStackView.addArrangedSubview(section)
    }

    // MARK: - 分组选择

    /// 打开分组选择页面
    @objc private func openGroupSelection() {
        let viewController = WebsiteGroupSelectionViewController()

        // 将当前已选分组传入选择页面
        viewController.selectedGroupName = selectedGroupName

        // 接收用户选择的分组名称
        viewController.onGroupSelected = { [weak self] groupName in
            guard let self else {
                return
            }

            // 更新当前选中的分组
            self.selectedGroupName = groupName

            // 更新分组按钮显示
            var configuration = self.groupButton.configuration
                ?? UIButton.Configuration.plain()

            configuration.title = groupName ?? "选择分组"
            configuration.baseForegroundColor = groupName == nil
                ? .secondaryLabel
                : .label

            self.groupButton.configuration = configuration
        }

        // 隐藏底部 Tab 栏
        viewController.hidesBottomBarWhenPushed = true

        // 进入分组选择页面
        navigationController?.pushViewController(
            viewController,
            animated: true
        )
    }

    // MARK: - 关联标签

    /// 创建关联标签选择区域
    private func setupTagField() {
        let section = makeSelectionSection(
            title: "关联标签",
            placeholder: "选择标签",
            button: tagButton
        )

        // 将标签选择区域添加到页面内容容器
        contentStackView.addArrangedSubview(section)

        // 点击关联标签入口，打开标签选择页面
        tagButton.addTarget(
            self,
            action: #selector(openTagSelection),
            for: .touchUpInside
        )
    }

    // MARK: - 收藏设置

    /// 创建收藏设置区域
    private func setupFavoriteField() {
        let titleLabel = UILabel()

        titleLabel.text = "添加到收藏"
        titleLabel.font = .systemFont(ofSize: 15)
        titleLabel.textColor = .label

        // 设置开关开启时的颜色
        favoriteSwitch.onTintColor = AppTheme.primaryColor

        let row = UIStackView(
            arrangedSubviews: [
                titleLabel,
                favoriteSwitch,
            ]
        )

        row.axis = .horizontal
        row.alignment = .center
        row.distribution = .equalSpacing

        let container = makeSectionContainer()

        container.addSubview(row)

        row.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            row.topAnchor.constraint(
                equalTo: container.topAnchor,
                constant: 16
            ),
            row.leadingAnchor.constraint(
                equalTo: container.leadingAnchor,
                constant: 15
            ),
            row.trailingAnchor.constraint(
                equalTo: container.trailingAnchor,
                constant: -15
            ),
            row.bottomAnchor.constraint(
                equalTo: container.bottomAnchor,
                constant: -16
            ),
        ])

        contentStackView.addArrangedSubview(container)
    }

    // MARK: - 通用输入组件

    /// 创建带标题的输入区域
    private func makeInputSection(
        title: String,
        placeholder: String,
        textField: UITextField
    ) -> UIView {
        let titleLabel = makeSectionTitle(title)

        textField.placeholder = placeholder
        textField.font = .systemFont(ofSize: 15)
        textField.textColor = .label
        textField.borderStyle = .none
        textField.clearButtonMode = .whileEditing
        textField.backgroundColor = .secondarySystemGroupedBackground
        textField.layer.cornerRadius = 10
        textField.translatesAutoresizingMaskIntoConstraints = false

        let container = makeSectionContainer()

        container.addSubview(titleLabel)
        container.addSubview(textField)

        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(
                equalTo: container.topAnchor,
                constant: 15
            ),
            titleLabel.leadingAnchor.constraint(
                equalTo: container.leadingAnchor,
                constant: 15
            ),

            textField.topAnchor.constraint(
                equalTo: titleLabel.bottomAnchor,
                constant: 12
            ),
            textField.leadingAnchor.constraint(
                equalTo: container.leadingAnchor,
                constant: 15
            ),
            textField.trailingAnchor.constraint(
                equalTo: container.trailingAnchor,
                constant: -15
            ),
            textField.heightAnchor.constraint(equalToConstant: 44),
            textField.bottomAnchor.constraint(
                equalTo: container.bottomAnchor,
                constant: -15
            ),
        ])

        return container
    }

    // MARK: - 通用选择组件

    /// 创建带标题的选择区域
    private func makeSelectionSection(
        title: String,
        placeholder: String,
        button: UIButton
    ) -> UIView {
        let titleLabel = makeSectionTitle(title)

        var configuration = UIButton.Configuration.plain()

        configuration.title = placeholder
        configuration.image = UIImage(systemName: "chevron.right")
        configuration.imagePlacement = .trailing
        configuration.imagePadding = 8
        configuration.baseForegroundColor = .secondaryLabel
        configuration.contentInsets = NSDirectionalEdgeInsets(
            top: 0,
            leading: 12,
            bottom: 0,
            trailing: 12
        )

        button.configuration = configuration
        button.backgroundColor = .secondarySystemGroupedBackground
        button.layer.cornerRadius = 10
        button.contentHorizontalAlignment = .fill

        let container = makeSectionContainer()

        container.addSubview(titleLabel)
        container.addSubview(button)

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        button.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(
                equalTo: container.topAnchor,
                constant: 15
            ),
            titleLabel.leadingAnchor.constraint(
                equalTo: container.leadingAnchor,
                constant: 15
            ),

            button.topAnchor.constraint(
                equalTo: titleLabel.bottomAnchor,
                constant: 12
            ),
            button.leadingAnchor.constraint(
                equalTo: container.leadingAnchor,
                constant: 15
            ),
            button.trailingAnchor.constraint(
                equalTo: container.trailingAnchor,
                constant: -15
            ),
            button.heightAnchor.constraint(equalToConstant: 44),
            button.bottomAnchor.constraint(
                equalTo: container.bottomAnchor,
                constant: -15
            ),
        ])

        return container
    }

    // MARK: - 通用页面样式

    /// 创建表单区域标题
    private func makeSectionTitle(_ title: String) -> UILabel {
        let label = UILabel()

        label.text = title
        label.font = .systemFont(ofSize: 15, weight: .medium)
        label.textColor = .label

        return label
    }

    /// 创建表单白色卡片容器
    private func makeSectionContainer() -> UIView {
        let view = UIView()

        view.backgroundColor = .secondarySystemGroupedBackground
        view.layer.cornerRadius = 14

        return view
    }

    // MARK: - 保存按钮

    /// 创建底部保存按钮
    private func setupSaveButton() {
        var configuration = UIButton.Configuration.filled()

        configuration.title = editingWebsite == nil
            ? "保存网址"
            : "保存修改"

        configuration.baseBackgroundColor = AppTheme.primaryColor
        configuration.baseForegroundColor = .white
        configuration.cornerStyle = .medium

        saveButton.configuration = configuration
        saveButton.translatesAutoresizingMaskIntoConstraints = false

        // 点击保存按钮，执行网址保存操作
        saveButton.addTarget(
            self,
            action: #selector(saveWebsite),
            for: .touchUpInside
        )

        view.addSubview(saveButton)

        NSLayoutConstraint.activate([
            saveButton.leadingAnchor.constraint(
                equalTo: view.leadingAnchor,
                constant: 20
            ),
            saveButton.trailingAnchor.constraint(
                equalTo: view.trailingAnchor,
                constant: -20
            ),
            saveButton.bottomAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.bottomAnchor,
                constant: -12
            ),
            saveButton.heightAnchor.constraint(equalToConstant: 50),
        ])
    }

    // MARK: - 标签选择

    /// 打开标签选择页面
    @objc private func openTagSelection() {
        let viewController = WebsiteTagSelectionViewController()

        // 将上一次选中的标签传入选择页面
        viewController.selectedTagNames = Set(selectedTagNames)

        // 将选中的标签回传到添加网址页面
        viewController.onTagsSelected = { [weak self] selectedTags in
            guard let self else {
                return
            }

            // 保存当前选中的标签
            self.selectedTagNames = selectedTags

            // 更新关联标签按钮显示
            if selectedTags.isEmpty {
                self.tagButton.configuration?.title = "选择标签"

            } else {
                self.tagButton.configuration?.title = selectedTags.joined(
                    separator: "、"
                )
            }
        }

        // 隐藏底部 Tab 栏
        viewController.hidesBottomBarWhenPushed = true

        // 打开标签选择页面
        navigationController?.pushViewController(
            viewController,
            animated: true
        )
    }

    // MARK: - 保存网址

    /// 保存当前填写的网址
    @objc private func saveWebsite() {
        // 获取并清理网址名称
        let name = nameTextField.text?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        // 获取并清理网址链接
        let urlString = urlTextField.text?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        // 检查网址名称是否填写
        guard !name.isEmpty else {
            showSaveError(message: "请输入网址名称")
            return
        }

        // 检查网址链接是否填写
        guard !urlString.isEmpty else {
            showSaveError(message: "请输入网址链接")
            return
        }

        // MARK: - 检查网址名称是否重复

        let normalizedName = name.lowercased()

        let isDuplicateName = WebsiteDataStore.shared.websiteItems.contains {
            let existingName = $0.name
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased()

            // 编辑时排除当前网址本身
            return existingName == normalizedName
                && $0.id != editingWebsite?.id
        }

        guard !isDuplicateName else {
            showSaveError(message: "网址名称已存在，请使用其他名称")
            return
        }

        // MARK: - 检查网址格式

        // 判断是否填写了协议头
        let hasScheme = urlString.range(
            of: #"^[a-zA-Z][a-zA-Z0-9+.-]*://"#,
            options: .regularExpression
        ) != nil

        // 没有协议头时，临时使用 HTTP 进行格式校验
        let validationString = hasScheme
            ? urlString
            : "http://" + urlString

        // 验证网址格式
        guard
            let url = URL(string: validationString),
            let scheme = url.scheme,
            !scheme.isEmpty,
            let host = url.host,
            !host.isEmpty
        else {
            showSaveError(message: "请输入有效的网址")
            return
        }

        // MARK: - 统一网址格式，用于重复判断

        func normalizedURL(_ value: String) -> String? {
            let trimmed = value.trimmingCharacters(
                in: .whitespacesAndNewlines
            )

            // 没有协议头时，按照网页实际加载规则使用 HTTPS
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

            // 协议和域名统一转为小写
            components.scheme = components.scheme?.lowercased()
            components.host = host.lowercased()

            // 默认端口不影响网址判断
            if components.scheme == "http",
               components.port == 80
            {
                components.port = nil
            } else if components.scheme == "https",
                      components.port == 443
            {
                components.port = nil
            }

            // 根路径末尾的 / 视为相同
            if components.path == "/" {
                components.path = ""
            }

            return components.string
        }

        // MARK: - 检查网址链接是否重复

        let normalizedURLString = normalizedURL(urlString)

        let isDuplicateURL = WebsiteDataStore.shared.websiteItems.contains {
            guard $0.id != editingWebsite?.id,
                  let existingURL = normalizedURL($0.url),
                  let currentURL = normalizedURLString
            else {
                return false
            }

            return existingURL == currentURL
        }

        guard !isDuplicateURL else {
            showSaveError(message: "网址链接已存在，请勿重复添加")
            return
        }

        // MARK: - 创建网址数据模型

        let website = WebsiteItem(
            id: editingWebsite?.id ?? UUID(),
            name: name,
            url: urlString,
            groupName: selectedGroupName ?? "",
            tags: selectedTagNames,
            isFavorite: favoriteSwitch.isOn
        )

        // 获取当前保存的网址数据
        var items = WebsiteDataStore.shared.websiteItems

        if let editingWebsite {
            // 找到原网址并更新，保留原来的 ID
            guard let index = items.firstIndex(where: {
                $0.id == editingWebsite.id
            }) else {
                showSaveError(message: "原网址不存在，无法保存修改")
                return
            }

            items[index] = website
        } else {
            // 新增网址
            items.append(website)
        }

        // 更新本地数据
        WebsiteDataStore.shared.websiteItems = items

        // 保存到本地
        WebsiteDataStore.shared.saveWebsiteItems()

        // 保存成功后返回网址管理页面
        navigationController?.popViewController(animated: true)
    }

    /// 显示网址保存错误提示
    private func showSaveError(message: String) {
        let alert = UIAlertController(
            title: "提示",
            message: message,
            preferredStyle: .alert
        )

        alert.addAction(
            UIAlertAction(title: "知道了", style: .default)
        )

        present(alert, animated: true)
    }
}
