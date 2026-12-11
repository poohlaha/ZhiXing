//
//  ModelManagementViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/11.
//

import UIKit

/// 模型管理页面
/// 支持搜索、添加、修改、左滑删除以及设置默认模型
final class ModelManagementViewController: UIViewController {
    // MARK: - 页面组件

    private let scrollView = UIScrollView()
    private let contentStackView = UIStackView()

    private let searchContainerView = UIView()
    private let searchTextField = UITextField()

    private let modelListView = UIView()
    private let addModelButton = UIButton(type: .system)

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

        reloadModelList()
    }

    // MARK: - 页面初始化

    private func setupView() {
        view.backgroundColor = SettingsStyle.pageBackgroundColor

        let tapGesture = UITapGestureRecognizer(
            target: self,
            action: #selector(dismissKeyboard)
        )
        tapGesture.cancelsTouchesInView = false
        view.addGestureRecognizer(tapGesture)
    }

    private func setupNavigationBar() {
        navigationItem.largeTitleDisplayMode = .never
        setupCustomNavigationBar(title: "模型管理")
    }

    private func setupUI() {
        setupAddModelButton()
        setupScrollView()
        setupSearchBar()
        setupModelListContainer()
    }

    /// 底部固定添加模型按钮（带 + 图标）
    private func setupAddModelButton() {
        var configuration = UIButton.Configuration.filled()
        configuration.title = "添加模型"
        configuration.image = UIImage(
            systemName: "plus",
            withConfiguration: UIImage.SymbolConfiguration(
                pointSize: 15,
                weight: .semibold
            )
        )
        configuration.imagePlacement = .leading
        configuration.imagePadding = 6
        configuration.baseBackgroundColor = AppTheme.primaryColor
        configuration.baseForegroundColor = .white
        configuration.cornerStyle = .medium
        configuration.titleTextAttributesTransformer =
            UIConfigurationTextAttributesTransformer { attributes in
                var updated = attributes
                updated.font = .systemFont(
                    ofSize: AppFontManager.shared.scaledSize(16),
                    weight: .medium
                )
                return updated
            }

        addModelButton.configuration = configuration
        addModelButton.layer.cornerRadius = 12
        addModelButton.clipsToBounds = true
        addModelButton.translatesAutoresizingMaskIntoConstraints = false
        addModelButton.addTarget(
            self,
            action: #selector(openAddModelPage),
            for: .touchUpInside
        )

        view.addSubview(addModelButton)

        NSLayoutConstraint.activate([
            addModelButton.leadingAnchor.constraint(
                equalTo: view.leadingAnchor,
                constant: SettingsStyle.pageHorizontalSpacing
            ),
            addModelButton.trailingAnchor.constraint(
                equalTo: view.trailingAnchor,
                constant: -SettingsStyle.pageHorizontalSpacing
            ),
            addModelButton.bottomAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.bottomAnchor,
                constant: -16
            ),
            addModelButton.heightAnchor.constraint(equalToConstant: 48),
        ])
    }

    /// 滚动视图
    private func setupScrollView() {
        scrollView.alwaysBounceVertical = true
        scrollView.keyboardDismissMode = .onDrag
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        contentStackView.axis = .vertical
        contentStackView.spacing = 14
        contentStackView.alignment = .fill
        contentStackView.distribution = .fill
        contentStackView.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(scrollView)
        scrollView.addSubview(contentStackView)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.topAnchor
            ),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(
                equalTo: addModelButton.topAnchor,
                constant: -12
            ),

            contentStackView.topAnchor.constraint(
                equalTo: scrollView.contentLayoutGuide.topAnchor,
                constant: 14
            ),
            contentStackView.leadingAnchor.constraint(
                equalTo: scrollView.contentLayoutGuide.leadingAnchor,
                constant: SettingsStyle.pageHorizontalSpacing
            ),
            contentStackView.trailingAnchor.constraint(
                equalTo: scrollView.contentLayoutGuide.trailingAnchor,
                constant: -SettingsStyle.pageHorizontalSpacing
            ),
            contentStackView.bottomAnchor.constraint(
                equalTo: scrollView.contentLayoutGuide.bottomAnchor,
                constant: -16
            ),
            contentStackView.widthAnchor.constraint(
                equalTo: scrollView.frameLayoutGuide.widthAnchor,
                constant: -(SettingsStyle.pageHorizontalSpacing * 2)
            ),
        ])
    }

    /// 顶部搜索框
    private func setupSearchBar() {
        searchContainerView.backgroundColor = SettingsStyle.cardBackgroundColor
        searchContainerView.layer.cornerRadius = 12
        searchContainerView.translatesAutoresizingMaskIntoConstraints = false

        let searchIcon = UIImageView(
            image: UIImage(systemName: "magnifyingglass")
        )
        searchIcon.tintColor = .secondaryLabel
        searchIcon.contentMode = .scaleAspectFit
        searchIcon.translatesAutoresizingMaskIntoConstraints = false

        searchTextField.placeholder = "搜索模型名称或网址"
        searchTextField.font = .systemFont(ofSize: 15)
        searchTextField.textColor = .label
        searchTextField.clearButtonMode = .whileEditing
        searchTextField.returnKeyType = .search
        searchTextField.translatesAutoresizingMaskIntoConstraints = false
        searchTextField.addTarget(
            self,
            action: #selector(searchTextChanged),
            for: .editingChanged
        )

        searchContainerView.addSubview(searchIcon)
        searchContainerView.addSubview(searchTextField)

        NSLayoutConstraint.activate([
            searchContainerView.heightAnchor.constraint(equalToConstant: 44),

            searchIcon.leadingAnchor.constraint(
                equalTo: searchContainerView.leadingAnchor,
                constant: 12
            ),
            searchIcon.centerYAnchor.constraint(
                equalTo: searchContainerView.centerYAnchor
            ),
            searchIcon.widthAnchor.constraint(equalToConstant: 18),
            searchIcon.heightAnchor.constraint(equalToConstant: 18),

            searchTextField.leadingAnchor.constraint(
                equalTo: searchIcon.trailingAnchor,
                constant: 8
            ),
            searchTextField.trailingAnchor.constraint(
                equalTo: searchContainerView.trailingAnchor,
                constant: -10
            ),
            searchTextField.topAnchor.constraint(equalTo: searchContainerView.topAnchor),
            searchTextField.bottomAnchor.constraint(equalTo: searchContainerView.bottomAnchor),
        ])

        contentStackView.addArrangedSubview(searchContainerView)
    }

    private func setupModelListContainer() {
        modelListView.backgroundColor = .clear
        modelListView.translatesAutoresizingMaskIntoConstraints = false
        contentStackView.addArrangedSubview(modelListView)
    }

    // MARK: - 列表刷新

    private var filteredModels: [AIModelItem] {
        let keyword = searchTextField.text?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased() ?? ""

        let allModels = AIModelDataStore.shared.models

        guard !keyword.isEmpty else {
            return allModels
        }

        return allModels.filter {
            $0.name.lowercased().contains(keyword)
                || $0.url.lowercased().contains(keyword)
        }
    }

    private func reloadModelList() {
        for subview in modelListView.subviews {
            subview.removeFromSuperview()
        }

        let displayedModels = filteredModels

        guard !displayedModels.isEmpty else {
            showEmptyState()
            AppFontManager.shared.apply(to: modelListView)
            return
        }

        let rowsStackView = UIStackView()
        rowsStackView.axis = .vertical
        rowsStackView.spacing = 10
        rowsStackView.alignment = .fill
        rowsStackView.distribution = .fill
        rowsStackView.translatesAutoresizingMaskIntoConstraints = false

        let defaultID = AIModelDataStore.shared.defaultModel?.id

        for model in displayedModels {
            let rowView = ModelRowView(
                model: model,
                isDefault: model.id == defaultID
            )

            rowView.onEditTapped = { [weak self] modelID in
                self?.openEditModelPage(modelID: modelID)
            }

            rowView.onDeleteTapped = { [weak self] modelID in
                self?.confirmDeleteModel(modelID: modelID)
            }

            rowsStackView.addArrangedSubview(rowView)
        }

        modelListView.addSubview(rowsStackView)

        NSLayoutConstraint.activate([
            rowsStackView.topAnchor.constraint(equalTo: modelListView.topAnchor),
            rowsStackView.leadingAnchor.constraint(equalTo: modelListView.leadingAnchor),
            rowsStackView.trailingAnchor.constraint(equalTo: modelListView.trailingAnchor),
            rowsStackView.bottomAnchor.constraint(equalTo: modelListView.bottomAnchor),
        ])

        AppFontManager.shared.apply(to: modelListView)
    }

    private func showEmptyState() {
        let hasKeyword = !(searchTextField.text?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .isEmpty ?? true)

        let emptyLabel = UILabel()
        emptyLabel.text = hasKeyword ? "未找到匹配的模型" : "暂无模型，点击下方按钮添加"
        emptyLabel.font = .systemFont(ofSize: 14)
        emptyLabel.textColor = .secondaryLabel
        emptyLabel.textAlignment = .center
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false

        modelListView.addSubview(emptyLabel)

        NSLayoutConstraint.activate([
            emptyLabel.topAnchor.constraint(equalTo: modelListView.topAnchor, constant: 60),
            emptyLabel.leadingAnchor.constraint(equalTo: modelListView.leadingAnchor, constant: 20),
            emptyLabel.trailingAnchor.constraint(equalTo: modelListView.trailingAnchor, constant: -20),
            emptyLabel.bottomAnchor.constraint(equalTo: modelListView.bottomAnchor, constant: -60),
        ])
    }

    // MARK: - 交互事件

    @objc private func dismissKeyboard() {
        view.endEditing(true)
    }

    @objc private func searchTextChanged() {
        reloadModelList()
    }

    @objc private func openAddModelPage() {
        let addVC = AddModelViewController()
        addVC.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(addVC, animated: true)
    }

    private func openEditModelPage(modelID: UUID) {
        guard let model = AIModelDataStore.shared.models.first(where: {
            $0.id == modelID
        }) else {
            return
        }

        let editVC = AddModelViewController()
        editVC.configureForEditing(model)
        editVC.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(editVC, animated: true)
    }

    private func confirmDeleteModel(modelID: UUID) {
        guard let model = AIModelDataStore.shared.models.first(where: {
            $0.id == modelID
        }) else {
            return
        }

        let alert = UIAlertController(
            title: "删除模型",
            message: "确定要删除「\(model.name)」吗？删除后将无法恢复。",
            preferredStyle: .alert
        )

        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(
            UIAlertAction(title: "删除", style: .destructive) { [weak self] _ in
                AIModelDataStore.shared.deleteModel(id: modelID)
                self?.reloadModelList()
            }
        )

        present(alert, animated: true)
    }
}
