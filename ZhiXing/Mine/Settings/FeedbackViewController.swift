//
//  FeedbackViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/11.
//

import PhotosUI
import UIKit

/// 反馈与投诉页面控制器
final class FeedbackViewController: UIViewController {
    // MARK: - 常量

    private let categories = ["功能建议", "体验问题", "界面优化", "投诉举报", "其他"]
    private let maxContentLength = 300
    private let maxImageCount = 3

    // MARK: - 状态

    private var selectedCategoryIndex = 0
    private var selectedImages: [UIImage] = []

    // MARK: - 页面组件

    private let scrollView = UIScrollView()
    private let contentStackView = UIStackView()

    private var categoryButtons: [UIButton] = []

    private let contentTextView = UITextView()
    private let placeholderLabel = UILabel()
    private let charCountLabel = UILabel()

    private let photoCountLabel = UILabel()
    private let photoStackView = UIStackView()

    private let contactTextField = UITextField()
    private let submitButton = UIButton(type: .system)

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = SettingsStyle.pageBackgroundColor
        setupNavigationBar()
        setupLayout()
        setupCategoryCard()
        setupDescriptionCard()
        setupContactCard()
        setupSubmitSection()
        setupKeyboardHandling()
        updateSubmitButtonState()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - 导航栏

    private func setupNavigationBar() {
        let historyButton = UIButton(type: .system)
        historyButton.setTitle("记录", for: .normal)
        historyButton.setTitleColor(AppTheme.primaryColor, for: .normal)
        historyButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .medium)
        historyButton.contentEdgeInsets = UIEdgeInsets(top: 6, left: 6, bottom: 6, right: 0)
        historyButton.addTarget(self, action: #selector(openHistoryTapped), for: .touchUpInside)

        setupCustomNavigationBar(
            title: "反馈与投诉",
            rightCustomView: historyButton
        )
    }

    // MARK: - 基础布局

    private func setupLayout() {
        scrollView.alwaysBounceVertical = true
        scrollView.keyboardDismissMode = .onDrag
        scrollView.showsVerticalScrollIndicator = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        tapGesture.cancelsTouchesInView = false
        scrollView.addGestureRecognizer(tapGesture)

        contentStackView.axis = .vertical
        contentStackView.spacing = 16
        contentStackView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStackView)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentStackView.topAnchor.constraint(
                equalTo: scrollView.contentLayoutGuide.topAnchor,
                constant: 16
            ),
            contentStackView.leadingAnchor.constraint(
                equalTo: scrollView.frameLayoutGuide.leadingAnchor,
                constant: SettingsStyle.cardHorizontalMargin
            ),
            contentStackView.trailingAnchor.constraint(
                equalTo: scrollView.frameLayoutGuide.trailingAnchor,
                constant: -SettingsStyle.cardHorizontalMargin
            ),
            contentStackView.bottomAnchor.constraint(
                equalTo: scrollView.contentLayoutGuide.bottomAnchor,
                constant: -32
            ),
        ])
    }

    // MARK: - 卡片一：反馈类型

    private func setupCategoryCard() {
        let card = makeCardContainer()

        let titleLabel = makeSectionTitle("反馈类型", required: true)

        let firstRow = UIStackView()
        firstRow.axis = .horizontal
        firstRow.spacing = 8
        firstRow.alignment = .leading

        let secondRow = UIStackView()
        secondRow.axis = .horizontal
        secondRow.spacing = 8
        secondRow.alignment = .leading

        categoryButtons.removeAll()

        for (index, title) in categories.enumerated() {
            let button = makeCategoryChipButton(title: title, tag: index)
            categoryButtons.append(button)
            if index < 3 {
                firstRow.addArrangedSubview(button)
            } else {
                secondRow.addArrangedSubview(button)
            }
        }

        let firstRowWrapper = makeLeftAlignedRow(firstRow)
        let secondRowWrapper = makeLeftAlignedRow(secondRow)

        let stack = UIStackView(arrangedSubviews: [
            titleLabel,
            firstRowWrapper,
            secondRowWrapper,
        ])
        stack.axis = .vertical
        stack.spacing = 10
        stack.setCustomSpacing(12, after: titleLabel)
        stack.translatesAutoresizingMaskIntoConstraints = false

        card.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 16),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -16),
        ])

        updateCategorySelection()
        contentStackView.addArrangedSubview(card)
    }

    // MARK: - 卡片二：问题描述与截图

    private func setupDescriptionCard() {
        let card = makeCardContainer()

        let titleLabel = makeSectionTitle("问题描述", required: true)

        let inputContainer = UIView()
        inputContainer.backgroundColor = .tertiarySystemGroupedBackground
        inputContainer.layer.cornerRadius = 10
        inputContainer.translatesAutoresizingMaskIntoConstraints = false

        contentTextView.font = .systemFont(ofSize: 15)
        contentTextView.textColor = .label
        contentTextView.backgroundColor = .clear
        contentTextView.textContainerInset = UIEdgeInsets(top: 10, left: 8, bottom: 26, right: 8)
        contentTextView.delegate = self
        contentTextView.translatesAutoresizingMaskIntoConstraints = false

        placeholderLabel.text = "请详细描述您遇到的问题或建议，帮助我们不断改进..."
        placeholderLabel.font = .systemFont(ofSize: 15)
        placeholderLabel.textColor = .placeholderText
        placeholderLabel.numberOfLines = 0
        placeholderLabel.translatesAutoresizingMaskIntoConstraints = false

        charCountLabel.text = "0 / \(maxContentLength)"
        charCountLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        charCountLabel.textColor = .secondaryLabel
        charCountLabel.translatesAutoresizingMaskIntoConstraints = false

        inputContainer.addSubview(contentTextView)
        inputContainer.addSubview(placeholderLabel)
        inputContainer.addSubview(charCountLabel)

        let photoHeaderStack = UIStackView()
        photoHeaderStack.axis = .horizontal
        photoHeaderStack.alignment = .center
        photoHeaderStack.translatesAutoresizingMaskIntoConstraints = false

        let photoTitleLabel = UILabel()
        photoTitleLabel.text = "上传截图（选填）"
        photoTitleLabel.font = .systemFont(ofSize: 13)
        photoTitleLabel.textColor = .secondaryLabel

        photoCountLabel.text = "0 / \(maxImageCount)"
        photoCountLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        photoCountLabel.textColor = .secondaryLabel

        photoHeaderStack.addArrangedSubview(photoTitleLabel)
        photoHeaderStack.addArrangedSubview(UIView())
        photoHeaderStack.addArrangedSubview(photoCountLabel)

        photoStackView.axis = .horizontal
        photoStackView.spacing = 12
        photoStackView.alignment = .center
        photoStackView.translatesAutoresizingMaskIntoConstraints = false

        let photoRowWrapper = makeLeftAlignedRow(photoStackView)

        card.addSubview(titleLabel)
        card.addSubview(inputContainer)
        card.addSubview(photoHeaderStack)
        card.addSubview(photoRowWrapper)

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: card.topAnchor, constant: 16),
            titleLabel.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            titleLabel.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),

            inputContainer.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 12),
            inputContainer.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            inputContainer.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
            inputContainer.heightAnchor.constraint(equalToConstant: 146),

            contentTextView.topAnchor.constraint(equalTo: inputContainer.topAnchor),
            contentTextView.leadingAnchor.constraint(equalTo: inputContainer.leadingAnchor),
            contentTextView.trailingAnchor.constraint(equalTo: inputContainer.trailingAnchor),
            contentTextView.bottomAnchor.constraint(equalTo: inputContainer.bottomAnchor),

            placeholderLabel.topAnchor.constraint(equalTo: inputContainer.topAnchor, constant: 10),
            placeholderLabel.leadingAnchor.constraint(equalTo: inputContainer.leadingAnchor, constant: 13),
            placeholderLabel.trailingAnchor.constraint(equalTo: inputContainer.trailingAnchor, constant: -13),

            charCountLabel.trailingAnchor.constraint(equalTo: inputContainer.trailingAnchor, constant: -12),
            charCountLabel.bottomAnchor.constraint(equalTo: inputContainer.bottomAnchor, constant: -8),

            photoHeaderStack.topAnchor.constraint(equalTo: inputContainer.bottomAnchor, constant: 16),
            photoHeaderStack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            photoHeaderStack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),

            photoRowWrapper.topAnchor.constraint(equalTo: photoHeaderStack.bottomAnchor, constant: 10),
            photoRowWrapper.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            photoRowWrapper.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
            photoRowWrapper.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -16),
        ])

        rebuildPhotoGrid()
        contentStackView.addArrangedSubview(card)
    }

    // MARK: - 卡片三：联系方式

    private func setupContactCard() {
        let card = makeCardContainer()

        let titleLabel = makeSectionTitle("联系方式", required: false)

        let inputBackground = UIView()
        inputBackground.backgroundColor = .tertiarySystemGroupedBackground
        inputBackground.layer.cornerRadius = 10
        inputBackground.translatesAutoresizingMaskIntoConstraints = false

        contactTextField.placeholder = "手机号 / 邮箱 / 微信号，便于联系您"
        contactTextField.font = .systemFont(ofSize: 15)
        contactTextField.textColor = .label
        contactTextField.clearButtonMode = .whileEditing
        contactTextField.returnKeyType = .done
        contactTextField.delegate = self
        contactTextField.translatesAutoresizingMaskIntoConstraints = false

        inputBackground.addSubview(contactTextField)
        card.addSubview(titleLabel)
        card.addSubview(inputBackground)

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: card.topAnchor, constant: 16),
            titleLabel.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            titleLabel.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),

            inputBackground.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 12),
            inputBackground.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            inputBackground.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
            inputBackground.heightAnchor.constraint(equalToConstant: 44),
            inputBackground.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -16),

            contactTextField.leadingAnchor.constraint(equalTo: inputBackground.leadingAnchor, constant: 12),
            contactTextField.trailingAnchor.constraint(equalTo: inputBackground.trailingAnchor, constant: -12),
            contactTextField.topAnchor.constraint(equalTo: inputBackground.topAnchor),
            contactTextField.bottomAnchor.constraint(equalTo: inputBackground.bottomAnchor),
        ])

        contentStackView.addArrangedSubview(card)
    }

    // MARK: - 提交按钮区

    private func setupSubmitSection() {
        submitButton.setTitle("提交反馈", for: .normal)
        submitButton.setTitleColor(.white, for: .normal)
        submitButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        submitButton.backgroundColor = AppTheme.primaryColor
        submitButton.layer.cornerRadius = 12
        submitButton.translatesAutoresizingMaskIntoConstraints = false
        submitButton.heightAnchor.constraint(equalToConstant: 48).isActive = true
        submitButton.addTarget(self, action: #selector(submitTapped), for: .touchUpInside)

        contentStackView.addArrangedSubview(submitButton)
    }

    // MARK: - 键盘适配

    private func setupKeyboardHandling() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(keyboardWillChangeFrame(_:)),
            name: UIResponder.keyboardWillChangeFrameNotification,
            object: nil
        )
    }

    @objc private func keyboardWillChangeFrame(_ notification: Notification) {
        guard let frameValue = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else {
            return
        }

        let convertedFrame = view.convert(frameValue, from: nil)
        let overlap = max(0, view.bounds.maxY - convertedFrame.minY)
        scrollView.contentInset.bottom = overlap
        scrollView.verticalScrollIndicatorInsets.bottom = overlap
    }

    @objc private func dismissKeyboard() {
        view.endEditing(true)
    }

    // MARK: - 视图构造工具

    private func makeCardContainer() -> UIView {
        let card = UIView()
        card.backgroundColor = SettingsStyle.cardBackgroundColor
        card.layer.cornerRadius = SettingsStyle.cardCornerRadius
        card.translatesAutoresizingMaskIntoConstraints = false
        return card
    }

    private func makeSectionTitle(_ title: String, required: Bool) -> UILabel {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false

        let attributed = NSMutableAttributedString(
            string: title,
            attributes: [
                .font: UIFont.systemFont(ofSize: 15, weight: .semibold),
                .foregroundColor: UIColor.label,
            ]
        )

        if required {
            attributed.append(
                NSAttributedString(
                    string: " *",
                    attributes: [
                        .font: UIFont.systemFont(ofSize: 15, weight: .semibold),
                        .foregroundColor: UIColor.systemRed,
                    ]
                )
            )
        } else {
            attributed.append(
                NSAttributedString(
                    string: "（选填）",
                    attributes: [
                        .font: UIFont.systemFont(ofSize: 13, weight: .regular),
                        .foregroundColor: UIColor.secondaryLabel,
                    ]
                )
            )
        }

        label.attributedText = attributed
        return label
    }

    private func makeCategoryChipButton(title: String, tag: Int) -> UIButton {
        let button = UIButton(type: .system)
        button.tag = tag
        button.setTitle(title, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 13, weight: .medium)
        button.contentEdgeInsets = UIEdgeInsets(top: 7, left: 14, bottom: 7, right: 14)
        button.layer.cornerRadius = 16
        button.layer.borderWidth = 1
        button.addTarget(self, action: #selector(categoryChipTapped(_:)), for: .touchUpInside)
        return button
    }

    private func makeLeftAlignedRow(_ innerStack: UIStackView) -> UIView {
        let wrapper = UIView()
        wrapper.translatesAutoresizingMaskIntoConstraints = false
        innerStack.translatesAutoresizingMaskIntoConstraints = false
        wrapper.addSubview(innerStack)

        NSLayoutConstraint.activate([
            innerStack.topAnchor.constraint(equalTo: wrapper.topAnchor),
            innerStack.leadingAnchor.constraint(equalTo: wrapper.leadingAnchor),
            innerStack.bottomAnchor.constraint(equalTo: wrapper.bottomAnchor),
            innerStack.trailingAnchor.constraint(lessThanOrEqualTo: wrapper.trailingAnchor),
        ])

        return wrapper
    }

    // MARK: - 状态刷新

    private func updateCategorySelection() {
        for button in categoryButtons {
            let isSelected = button.tag == selectedCategoryIndex
            if isSelected {
                button.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.12)
                button.setTitleColor(AppTheme.primaryColor, for: .normal)
                button.layer.borderColor = AppTheme.primaryColor.cgColor
            } else {
                button.backgroundColor = .tertiarySystemGroupedBackground
                button.setTitleColor(.secondaryLabel, for: .normal)
                button.layer.borderColor = UIColor.clear.cgColor
            }
        }
    }

    private func updateSubmitButtonState() {
        let text = contentTextView.text ?? ""
        let hasContent = !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        placeholderLabel.isHidden = !text.isEmpty
        charCountLabel.text = "\(text.count) / \(maxContentLength)"
        submitButton.isEnabled = hasContent
        submitButton.alpha = hasContent ? 1.0 : 0.45
    }

    private func rebuildPhotoGrid() {
        for subview in photoStackView.arrangedSubviews {
            photoStackView.removeArrangedSubview(subview)
            subview.removeFromSuperview()
        }

        for (index, image) in selectedImages.enumerated() {
            let itemView = makePhotoPreviewItem(image: image, index: index)
            photoStackView.addArrangedSubview(itemView)
        }

        if selectedImages.count < maxImageCount {
            let addButton = makeAddPhotoButton()
            photoStackView.addArrangedSubview(addButton)
        }

        photoCountLabel.text = "\(selectedImages.count) / \(maxImageCount)"
    }

    private func makePhotoPreviewItem(image: UIImage, index: Int) -> UIView {
        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false

        let imageView = UIImageView(image: image)
        imageView.contentMode = .scaleAspectFill
        imageView.layer.cornerRadius = 10
        imageView.clipsToBounds = true
        imageView.translatesAutoresizingMaskIntoConstraints = false

        let deleteButton = UIButton(type: .system)
        deleteButton.tag = index
        let config = UIImage.SymbolConfiguration(pointSize: 10, weight: .bold)
        deleteButton.setImage(UIImage(systemName: "xmark", withConfiguration: config), for: .normal)
        deleteButton.tintColor = .white
        deleteButton.backgroundColor = UIColor.black.withAlphaComponent(0.65)
        deleteButton.layer.cornerRadius = 10
        deleteButton.translatesAutoresizingMaskIntoConstraints = false
        deleteButton.addTarget(self, action: #selector(removePhotoTapped(_:)), for: .touchUpInside)

        container.addSubview(imageView)
        container.addSubview(deleteButton)

        NSLayoutConstraint.activate([
            container.widthAnchor.constraint(equalToConstant: 76),
            container.heightAnchor.constraint(equalToConstant: 76),

            imageView.topAnchor.constraint(equalTo: container.topAnchor),
            imageView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            imageView.bottomAnchor.constraint(equalTo: container.bottomAnchor),

            deleteButton.topAnchor.constraint(equalTo: container.topAnchor, constant: -6),
            deleteButton.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: 6),
            deleteButton.widthAnchor.constraint(equalToConstant: 20),
            deleteButton.heightAnchor.constraint(equalToConstant: 20),
        ])

        return container
    }

    private func makeAddPhotoButton() -> UIButton {
        let button = UIButton(type: .system)
        let config = UIImage.SymbolConfiguration(pointSize: 22, weight: .regular)
        button.setImage(UIImage(systemName: "plus", withConfiguration: config), for: .normal)
        button.tintColor = .secondaryLabel
        button.backgroundColor = .tertiarySystemGroupedBackground
        button.layer.cornerRadius = 10
        button.layer.borderWidth = 1
        button.layer.borderColor = UIColor.separator.cgColor
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: #selector(addPhotoTapped), for: .touchUpInside)

        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(equalToConstant: 76),
            button.heightAnchor.constraint(equalToConstant: 76),
        ])

        return button
    }

    // MARK: - 交互事件

    @objc private func categoryChipTapped(_ sender: UIButton) {
        selectedCategoryIndex = sender.tag
        updateCategorySelection()
    }

    @objc private func addPhotoTapped() {
        dismissKeyboard()
        let remaining = maxImageCount - selectedImages.count
        guard remaining > 0 else { return }

        var configuration = PHPickerConfiguration(photoLibrary: .shared())
        configuration.filter = .images
        configuration.selectionLimit = remaining

        let picker = PHPickerViewController(configuration: configuration)
        picker.delegate = self
        present(picker, animated: true)
    }

    @objc private func removePhotoTapped(_ sender: UIButton) {
        let index = sender.tag
        guard selectedImages.indices.contains(index) else { return }
        selectedImages.remove(at: index)
        rebuildPhotoGrid()
    }

    @objc private func openHistoryTapped() {
        let historyVC = FeedbackHistoryViewController()
        navigationController?.pushViewController(historyVC, animated: true)
    }

    @objc private func submitTapped() {
        dismissKeyboard()

        let trimmedContent = contentTextView.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedContent.isEmpty else { return }

        let category = categories[selectedCategoryIndex]
        let trimmedContact = contactTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        FeedbackDataStore.shared.addRecord(
            category: category,
            content: trimmedContent,
            contact: trimmedContact,
            images: selectedImages
        )

        let alert = UIAlertController(
            title: "提交成功",
            message: "已收到您的「\(category)」反馈并保存至本地记录，感谢您帮助「\(AppConfig.appName)」变得更好！",
            preferredStyle: .alert
        )
        alert.addAction(
            UIAlertAction(title: "查看记录", style: .default) { [weak self] _ in
                self?.resetForm()
                self?.openHistoryTapped()
            }
        )
        alert.addAction(
            UIAlertAction(title: "好的", style: .cancel) { [weak self] _ in
                self?.resetForm()
            }
        )

        present(alert, animated: true)
    }

    private func resetForm() {
        selectedCategoryIndex = 0
        updateCategorySelection()
        contentTextView.text = ""
        contactTextField.text = ""
        selectedImages.removeAll()
        rebuildPhotoGrid()
        updateSubmitButtonState()
    }
}

// MARK: - UITextViewDelegate

extension FeedbackViewController: UITextViewDelegate {
    func textViewDidChange(_ textView: UITextView) {
        if let text = textView.text, text.count > maxContentLength {
            textView.text = String(text.prefix(maxContentLength))
        }
        updateSubmitButtonState()
    }
}

// MARK: - UITextFieldDelegate

extension FeedbackViewController: UITextFieldDelegate {
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }
}

// MARK: - PHPickerViewControllerDelegate

extension FeedbackViewController: PHPickerViewControllerDelegate {
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)

        guard !results.isEmpty else { return }

        let group = DispatchGroup()
        var loadedImages: [UIImage] = []
        let lock = NSLock()

        for result in results {
            let provider = result.itemProvider
            guard provider.canLoadObject(ofClass: UIImage.self) else { continue }

            group.enter()
            provider.loadObject(ofClass: UIImage.self) { object, _ in
                defer { group.leave() }
                if let image = object as? UIImage {
                    lock.lock()
                    loadedImages.append(image)
                    lock.unlock()
                }
            }
        }

        group.notify(queue: .main) { [weak self] in
            guard let self else { return }
            let remaining = max(0, self.maxImageCount - self.selectedImages.count)
            self.selectedImages.append(contentsOf: loadedImages.prefix(remaining))
            self.rebuildPhotoGrid()
        }
    }
}
