//
//  AddModelViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/11.
//

import UIKit

/// 添加 / 编辑模型页面
final class AddModelViewController: UIViewController {
    // MARK: - 页面组件

    private let scrollView = UIScrollView()
    private let contentStackView = UIStackView()

    private let nameTextField = UITextField()
    private let urlTextField = UITextField()
    private let defaultSwitch = UISwitch()
    private let saveButton = UIButton(type: .system)

    /// 当前正在编辑的模型，nil 表示新增
    private var editingModel: AIModelItem?

    /// 配置当前页面为编辑模式
    func configureForEditing(_ model: AIModelItem) {
        editingModel = model
    }

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()

        setupView()
        setupNavigationBar()
        setupUI()
        fillEditingDataIfNeeded()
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
        setupCustomNavigationBar(
            title: editingModel == nil ? "添加模型" : "编辑模型"
        )
    }

    private func setupUI() {
        setupSaveButton()
        setupScrollView()
        setupFormCard()
        setupDefaultSwitchCard()
    }

    /// 底部保存按钮
    private func setupSaveButton() {
        saveButton.setTitle("保存", for: .normal)
        saveButton.setTitleColor(.white, for: .normal)
        saveButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .medium)
        saveButton.backgroundColor = AppTheme.primaryColor
        saveButton.layer.cornerRadius = 12
        saveButton.translatesAutoresizingMaskIntoConstraints = false
        saveButton.addTarget(
            self,
            action: #selector(saveButtonTapped),
            for: .touchUpInside
        )

        view.addSubview(saveButton)

        NSLayoutConstraint.activate([
            saveButton.leadingAnchor.constraint(
                equalTo: view.leadingAnchor,
                constant: SettingsStyle.pageHorizontalSpacing
            ),
            saveButton.trailingAnchor.constraint(
                equalTo: view.trailingAnchor,
                constant: -SettingsStyle.pageHorizontalSpacing
            ),
            saveButton.bottomAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.bottomAnchor,
                constant: -16
            ),
            saveButton.heightAnchor.constraint(equalToConstant: 48),
        ])
    }

    /// 滚动容器与内容栈
    private func setupScrollView() {
        scrollView.alwaysBounceVertical = true
        scrollView.keyboardDismissMode = .interactive
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        contentStackView.axis = .vertical
        contentStackView.spacing = 16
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
                equalTo: saveButton.topAnchor,
                constant: -12
            ),

            contentStackView.topAnchor.constraint(
                equalTo: scrollView.contentLayoutGuide.topAnchor,
                constant: 16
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

    /// 名称与访问地址输入卡片
    private func setupFormCard() {
        let cardView = UIView()
        cardView.backgroundColor = SettingsStyle.cardBackgroundColor
        cardView.layer.cornerRadius = SettingsStyle.cardCornerRadius
        cardView.translatesAutoresizingMaskIntoConstraints = false

        let nameTitleLabel = makeFieldTitleLabel("模型名称")
        configureTextField(
            nameTextField,
            placeholder: "例如：Claude、DeepSeek",
            keyboardType: .default
        )

        let urlTitleLabel = makeFieldTitleLabel("访问地址")
        configureTextField(
            urlTextField,
            placeholder: "例如：https://claude.ai",
            keyboardType: .URL
        )
        urlTextField.autocapitalizationType = .none
        urlTextField.autocorrectionType = .no

        let stackView = UIStackView(
            arrangedSubviews: [
                nameTitleLabel,
                nameTextField,
                urlTitleLabel,
                urlTextField,
            ]
        )
        stackView.axis = .vertical
        stackView.spacing = 10
        stackView.setCustomSpacing(16, after: nameTextField)
        stackView.translatesAutoresizingMaskIntoConstraints = false

        cardView.addSubview(stackView)

        NSLayoutConstraint.activate([
            stackView.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 16),
            stackView.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 16),
            stackView.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -16),
            stackView.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -16),
            nameTextField.heightAnchor.constraint(equalToConstant: 44),
            urlTextField.heightAnchor.constraint(equalToConstant: 44),
        ])

        contentStackView.addArrangedSubview(cardView)
    }

    /// 设为默认开关卡片
    private func setupDefaultSwitchCard() {
        let cardView = UIView()
        cardView.backgroundColor = SettingsStyle.cardBackgroundColor
        cardView.layer.cornerRadius = SettingsStyle.cardCornerRadius
        cardView.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = UILabel()
        titleLabel.text = "设为默认"
        titleLabel.font = .systemFont(ofSize: 16, weight: .medium)
        titleLabel.textColor = .label
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        let subtitleLabel = UILabel()
        subtitleLabel.text = "开启后 AI 助手默认优先打开该模型"
        subtitleLabel.font = .systemFont(ofSize: 12)
        subtitleLabel.textColor = .secondaryLabel
        subtitleLabel.numberOfLines = 0
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false

        let textStackView = UIStackView(
            arrangedSubviews: [titleLabel, subtitleLabel]
        )
        textStackView.axis = .vertical
        textStackView.spacing = 4
        textStackView.translatesAutoresizingMaskIntoConstraints = false

        defaultSwitch.onTintColor = AppTheme.primaryColor
        defaultSwitch.translatesAutoresizingMaskIntoConstraints = false

        cardView.addSubview(textStackView)
        cardView.addSubview(defaultSwitch)

        NSLayoutConstraint.activate([
            textStackView.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 14),
            textStackView.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 16),
            textStackView.trailingAnchor.constraint(
                lessThanOrEqualTo: defaultSwitch.leadingAnchor,
                constant: -12
            ),
            textStackView.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -14),

            defaultSwitch.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -16),
            defaultSwitch.centerYAnchor.constraint(equalTo: cardView.centerYAnchor),
        ])

        contentStackView.addArrangedSubview(cardView)
    }

    private func makeFieldTitleLabel(_ text: String) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = .systemFont(ofSize: 13, weight: .medium)
        label.textColor = .secondaryLabel
        return label
    }

    private func configureTextField(
        _ textField: UITextField,
        placeholder: String,
        keyboardType: UIKeyboardType
    ) {
        textField.placeholder = placeholder
        textField.font = .systemFont(ofSize: 15)
        textField.textColor = .label
        textField.backgroundColor = SettingsStyle.pageBackgroundColor
        textField.layer.cornerRadius = 10
        textField.clearButtonMode = .whileEditing
        textField.keyboardType = keyboardType
        textField.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 44))
        textField.leftViewMode = .always
        textField.translatesAutoresizingMaskIntoConstraints = false
    }

    private func fillEditingDataIfNeeded() {
        guard let editingModel else {
            defaultSwitch.isOn = false
            return
        }

        nameTextField.text = editingModel.name
        urlTextField.text = editingModel.url
        defaultSwitch.isOn = AIModelDataStore.shared.defaultModelID == editingModel.id
    }

    // MARK: - 事件处理

    @objc private func dismissKeyboard() {
        view.endEditing(true)
    }

    @objc private func saveButtonTapped() {
        let name = nameTextField.text?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        let urlString = urlTextField.text?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        // 1. 校验名称非空
        guard !name.isEmpty else {
            showSaveError(message: "请输入模型名称")
            return
        }

        // 2. 校验访问地址非空
        guard !urlString.isEmpty else {
            showSaveError(message: "请输入访问地址")
            return
        }

        // 3. 检查名称是否重复（忽略大小写，编辑时排除自身）
        let normalizedName = name.lowercased()
        let isDuplicateName = AIModelDataStore.shared.models.contains {
            $0.id != editingModel?.id
                && $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == normalizedName
        }

        guard !isDuplicateName else {
            showSaveError(message: "模型名称已存在，请使用其他名称")
            return
        }

        // 4. 校验网址格式（与添加网址保持一致，不修改用户原始输入）
        guard AIModelDataStore.isValidURL(urlString) else {
            showSaveError(message: "请输入有效的访问地址")
            return
        }

        // 5. 规范化网址查重（编辑时排除自身）
        let normalizedURL = AIModelDataStore.normalizedURL(urlString)
        let isDuplicateURL = AIModelDataStore.shared.models.contains {
            guard $0.id != editingModel?.id,
                  let existing = AIModelDataStore.normalizedURL($0.url),
                  let current = normalizedURL
            else {
                return false
            }

            return existing == current
        }

        guard !isDuplicateURL else {
            showSaveError(message: "访问地址已存在，请勿重复添加")
            return
        }

        // 6. 保存（原样保留用户输入的访问地址）
        if let editingModel {
            let updated = AIModelDataStore.shared.updateModel(
                id: editingModel.id,
                name: name,
                url: urlString,
                isDefault: defaultSwitch.isOn
            )

            guard updated else {
                showSaveError(message: "原模型不存在，无法保存修改")
                return
            }
        } else {
            AIModelDataStore.shared.addModel(
                name: name,
                url: urlString,
                isDefault: defaultSwitch.isOn
            )
        }

        navigationController?.popViewController(animated: true)
    }

    /// 显示保存校验提示弹框（与添加网址保持一致）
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
