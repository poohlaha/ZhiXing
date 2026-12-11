//
//  ProfileViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/11.
//

import UIKit

/// 个人资料页面
/// 展示头像、昵称和完整手机号（手机号只读不可修改）
final class ProfileViewController: UIViewController {
    // MARK: - 页面组件

    private let settingsPageView = SettingsPageView()
    private let profileCardView = SettingsCardView()

    private let avatarThumbnailView = UIImageView()
    private let nicknameValueLabel = UILabel()
    private let phoneValueLabel = UILabel()

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()

        setupNavigationBar()
        setupUI()
        refreshProfileData()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(refreshProfileData),
            name: AuthSessionManager.profileDidChangeNotification,
            object: nil
        )
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)

        navigationController?.setNavigationBarHidden(false, animated: animated)
        refreshProfileData()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - 导航栏

    private func setupNavigationBar() {
        setupCustomNavigationBar(title: "个人资料")
    }

    // MARK: - 页面布局

    private func setupUI() {
        settingsPageView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(settingsPageView)

        NSLayoutConstraint.activate([
            settingsPageView.topAnchor.constraint(equalTo: view.topAnchor),
            settingsPageView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            settingsPageView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            settingsPageView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        profileCardView.addRow(makeAvatarRow())
        profileCardView.addRow(makeNicknameRow())
        profileCardView.addRow(makePhoneRow())

        settingsPageView.addCard(profileCardView)
    }

    /// 头像行（右侧 52x52 圆角头像 + 箭头）
    private func makeAvatarRow() -> UIView {
        let rowView = UIView()
        rowView.backgroundColor = .clear
        rowView.isUserInteractionEnabled = true

        let titleLabel = makeRowTitleLabel("头像")

        avatarThumbnailView.contentMode = .scaleAspectFill
        avatarThumbnailView.layer.cornerRadius = 8
        avatarThumbnailView.layer.borderWidth = 0.5
        avatarThumbnailView.layer.borderColor = UIColor.separator.cgColor
        avatarThumbnailView.clipsToBounds = true
        avatarThumbnailView.backgroundColor = .clear
        avatarThumbnailView.translatesAutoresizingMaskIntoConstraints = false

        let arrowView = makeArrowView()

        rowView.addSubview(titleLabel)
        rowView.addSubview(avatarThumbnailView)
        rowView.addSubview(arrowView)

        NSLayoutConstraint.activate([
            rowView.heightAnchor.constraint(equalToConstant: SettingsStyle.rowHeight),

            titleLabel.leadingAnchor.constraint(
                equalTo: rowView.leadingAnchor,
                constant: SettingsStyle.pageHorizontalSpacing
            ),
            titleLabel.centerYAnchor.constraint(equalTo: rowView.centerYAnchor),

            arrowView.trailingAnchor.constraint(
                equalTo: rowView.trailingAnchor,
                constant: -SettingsStyle.arrowTrailingSpacing
            ),
            arrowView.centerYAnchor.constraint(equalTo: rowView.centerYAnchor),
            arrowView.widthAnchor.constraint(equalToConstant: 8),
            arrowView.heightAnchor.constraint(equalToConstant: 14),

            avatarThumbnailView.trailingAnchor.constraint(
                equalTo: arrowView.leadingAnchor,
                constant: -10
            ),
            avatarThumbnailView.centerYAnchor.constraint(equalTo: rowView.centerYAnchor),
            avatarThumbnailView.widthAnchor.constraint(equalToConstant: 38),
            avatarThumbnailView.heightAnchor.constraint(equalToConstant: 38),
        ])

        let tap = UITapGestureRecognizer(
            target: self,
            action: #selector(avatarRowTapped)
        )
        rowView.addGestureRecognizer(tap)

        return rowView
    }

    /// 昵称行（右侧当前昵称 + 箭头）
    private func makeNicknameRow() -> UIView {
        let rowView = UIView()
        rowView.backgroundColor = .clear
        rowView.isUserInteractionEnabled = true

        let titleLabel = makeRowTitleLabel("昵称")

        nicknameValueLabel.font = .systemFont(ofSize: 15)
        nicknameValueLabel.textColor = .secondaryLabel
        nicknameValueLabel.textAlignment = .right
        nicknameValueLabel.lineBreakMode = .byTruncatingTail
        nicknameValueLabel.translatesAutoresizingMaskIntoConstraints = false

        let arrowView = makeArrowView()

        rowView.addSubview(titleLabel)
        rowView.addSubview(nicknameValueLabel)
        rowView.addSubview(arrowView)

        NSLayoutConstraint.activate([
            rowView.heightAnchor.constraint(equalToConstant: SettingsStyle.rowHeight),

            titleLabel.leadingAnchor.constraint(
                equalTo: rowView.leadingAnchor,
                constant: SettingsStyle.pageHorizontalSpacing
            ),
            titleLabel.centerYAnchor.constraint(equalTo: rowView.centerYAnchor),

            arrowView.trailingAnchor.constraint(
                equalTo: rowView.trailingAnchor,
                constant: -SettingsStyle.arrowTrailingSpacing
            ),
            arrowView.centerYAnchor.constraint(equalTo: rowView.centerYAnchor),
            arrowView.widthAnchor.constraint(equalToConstant: 8),
            arrowView.heightAnchor.constraint(equalToConstant: 14),

            nicknameValueLabel.leadingAnchor.constraint(
                greaterThanOrEqualTo: titleLabel.trailingAnchor,
                constant: 16
            ),
            nicknameValueLabel.trailingAnchor.constraint(
                equalTo: arrowView.leadingAnchor,
                constant: -8
            ),
            nicknameValueLabel.centerYAnchor.constraint(equalTo: rowView.centerYAnchor),
        ])

        let tap = UITapGestureRecognizer(
            target: self,
            action: #selector(nicknameRowTapped)
        )
        rowView.addGestureRecognizer(tap)

        return rowView
    }

    /// 手机号行（显示完整手机号，无箭头，不可修改）
    private func makePhoneRow() -> UIView {
        let rowView = UIView()
        rowView.backgroundColor = .clear

        let titleLabel = makeRowTitleLabel("手机号")

        phoneValueLabel.font = .systemFont(ofSize: 15)
        phoneValueLabel.textColor = .secondaryLabel
        phoneValueLabel.textAlignment = .right
        phoneValueLabel.translatesAutoresizingMaskIntoConstraints = false

        rowView.addSubview(titleLabel)
        rowView.addSubview(phoneValueLabel)

        NSLayoutConstraint.activate([
            rowView.heightAnchor.constraint(equalToConstant: SettingsStyle.rowHeight),

            titleLabel.leadingAnchor.constraint(
                equalTo: rowView.leadingAnchor,
                constant: SettingsStyle.pageHorizontalSpacing
            ),
            titleLabel.centerYAnchor.constraint(equalTo: rowView.centerYAnchor),

            phoneValueLabel.leadingAnchor.constraint(
                greaterThanOrEqualTo: titleLabel.trailingAnchor,
                constant: 16
            ),
            phoneValueLabel.trailingAnchor.constraint(
                equalTo: rowView.trailingAnchor,
                constant: -SettingsStyle.arrowTrailingSpacing
            ),
            phoneValueLabel.centerYAnchor.constraint(equalTo: rowView.centerYAnchor),
        ])

        return rowView
    }

    private func makeRowTitleLabel(_ text: String) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = SettingsStyle.titleFont
        label.textColor = .label
        label.setContentHuggingPriority(.required, for: .horizontal)
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }

    private func makeArrowView() -> UIImageView {
        let imageView = UIImageView(image: UIImage(systemName: "chevron.right"))
        imageView.tintColor = SettingsStyle.arrowColor
        imageView.contentMode = .scaleAspectFit
        imageView.translatesAutoresizingMaskIntoConstraints = false
        return imageView
    }

    // MARK: - 数据刷新

    @objc private func refreshProfileData() {
        let session = AuthSessionManager.shared

        avatarThumbnailView.image = session.avatarImage ?? AuthSessionManager.defaultAvatarImage
        avatarThumbnailView.contentMode = .scaleAspectFill

        nicknameValueLabel.text = session.displayNickname
        phoneValueLabel.text = session.phoneNumber.isEmpty ? "未绑定" : session.phoneNumber
    }

    // MARK: - 页面跳转

    @objc private func avatarRowTapped() {
        let avatarVC = ProfileAvatarViewController()
        avatarVC.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(avatarVC, animated: true)
    }

    @objc private func nicknameRowTapped() {
        let editNicknameVC = EditNicknameViewController()
        editNicknameVC.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(editNicknameVC, animated: true)
    }
}
