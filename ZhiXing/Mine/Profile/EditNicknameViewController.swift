//
//  EditNicknameViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/11.
//

import UIKit

/// 修改昵称页面
final class EditNicknameViewController: UIViewController {
    // MARK: - 控件

    private let cardView = UIView()
    private let nicknameTextField = UITextField()
    private let tipLabel = UILabel()
    private let saveButton = UIButton(type: .system)

    private let maxNicknameLength = 16

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()

        setupView()
        setupNavigationBar()
        setupUI()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)

        nicknameTextField.becomeFirstResponder()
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
        setupCustomNavigationBar(title: "修改昵称")
    }

    private func setupUI() {
        cardView.backgroundColor = SettingsStyle.cardBackgroundColor
        cardView.layer.cornerRadius = SettingsStyle.cardCornerRadius
        cardView.translatesAutoresizingMaskIntoConstraints = false

        nicknameTextField.text = AuthSessionManager.shared.displayNickname
        nicknameTextField.placeholder = "请输入昵称（最多 \(maxNicknameLength) 字）"
        nicknameTextField.font = .systemFont(ofSize: 16)
        nicknameTextField.textColor = .label
        nicknameTextField.clearButtonMode = .whileEditing
        nicknameTextField.returnKeyType = .done
        nicknameTextField.delegate = self
        nicknameTextField.translatesAutoresizingMaskIntoConstraints = false

        cardView.addSubview(nicknameTextField)

        tipLabel.text = "好名字更容易记住，最多 \(maxNicknameLength) 个字符"
        tipLabel.font = .systemFont(ofSize: 12)
        tipLabel.textColor = .secondaryLabel
        tipLabel.translatesAutoresizingMaskIntoConstraints = false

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

        view.addSubview(cardView)
        view.addSubview(tipLabel)
        view.addSubview(saveButton)

        NSLayoutConstraint.activate([
            cardView.topAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.topAnchor,
                constant: 16
            ),
            cardView.leadingAnchor.constraint(
                equalTo: view.leadingAnchor,
                constant: SettingsStyle.pageHorizontalSpacing
            ),
            cardView.trailingAnchor.constraint(
                equalTo: view.trailingAnchor,
                constant: -SettingsStyle.pageHorizontalSpacing
            ),

            nicknameTextField.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 12),
            nicknameTextField.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 16),
            nicknameTextField.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -16),
            nicknameTextField.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -12),
            nicknameTextField.heightAnchor.constraint(equalToConstant: 36),

            tipLabel.topAnchor.constraint(equalTo: cardView.bottomAnchor, constant: 10),
            tipLabel.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 6),
            tipLabel.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -6),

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

    // MARK: - 事件处理

    @objc private func dismissKeyboard() {
        view.endEditing(true)
    }

    @objc private func saveButtonTapped() {
        view.endEditing(true)

        let value = nicknameTextField.text?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        guard !value.isEmpty else {
            showTipAlert(message: "请输入昵称")
            return
        }

        guard value.count <= maxNicknameLength else {
            showTipAlert(message: "昵称最多 \(maxNicknameLength) 个字符")
            return
        }

        AuthSessionManager.shared.updateNickname(value)
        navigationController?.popViewController(animated: true)
    }

    private func showTipAlert(message: String) {
        let alert = UIAlertController(
            title: "提示",
            message: message,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "知道了", style: .default))
        present(alert, animated: true)
    }
}

// MARK: - UITextFieldDelegate

extension EditNicknameViewController: UITextFieldDelegate {
    func textFieldShouldReturn(_: UITextField) -> Bool {
        saveButtonTapped()
        return true
    }
}
