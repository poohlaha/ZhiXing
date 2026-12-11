//
//  ProfileAvatarViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/11.
//

import PhotosUI
import UIKit

/// 个人头像全屏预览与更换页面（参考微信纯黑大图风格）
final class ProfileAvatarViewController: UIViewController {
    // MARK: - 控件

    private let avatarImageView = UIImageView()

    /// 保存进入本页前的导航栏外观，离开时恢复
    private var previousStandardAppearance: UINavigationBarAppearance?
    private var previousScrollEdgeAppearance: UINavigationBarAppearance?
    private var previousTintColor: UIColor?

    override var preferredStatusBarStyle: UIStatusBarStyle {
        .lightContent
    }

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = .black

        setupNavigationBar()
        setupAvatarPreview()
        refreshAvatar()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)

        applyDarkNavigationBar()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)

        restoreNavigationBar()
    }

    // MARK: - 导航栏

    private func setupNavigationBar() {
        setupCustomNavigationBar(
            title: "个人头像",
            leftAction: NavigationAction(
                imageName: "chevron.backward",
                accessibilityLabel: "返回",
                action: { [weak self] in
                    self?.navigationController?.popViewController(animated: true)
                },
                tintColor: .white
            ),
            rightActions: [
                NavigationAction(
                    imageName: "ellipsis",
                    accessibilityLabel: "更多操作",
                    action: { [weak self] in
                        self?.showAvatarActionSheet()
                    },
                    tintColor: .white
                ),
            ]
        )
    }

    private func applyDarkNavigationBar() {
        guard let navBar = navigationController?.navigationBar else {
            return
        }

        if previousStandardAppearance == nil {
            previousStandardAppearance = navBar.standardAppearance
            previousScrollEdgeAppearance = navBar.scrollEdgeAppearance
            previousTintColor = navBar.tintColor
        }

        let darkAppearance = UINavigationBarAppearance()
        darkAppearance.configureWithOpaqueBackground()
        darkAppearance.backgroundColor = .black
        darkAppearance.shadowColor = .clear
        darkAppearance.titleTextAttributes = [
            .foregroundColor: UIColor.white,
            .font: UIFont.systemFont(
                ofSize: AppFontManager.shared.scaledSize(17),
                weight: .semibold
            ),
        ]

        navBar.standardAppearance = darkAppearance
        navBar.scrollEdgeAppearance = darkAppearance
        navBar.tintColor = .white
    }

    private func restoreNavigationBar() {
        guard let navBar = navigationController?.navigationBar,
              let standard = previousStandardAppearance
        else {
            return
        }

        navBar.standardAppearance = standard
        navBar.scrollEdgeAppearance = previousScrollEdgeAppearance ?? standard
        navBar.tintColor = previousTintColor ?? .label
    }

    // MARK: - 大图预览

    private func setupAvatarPreview() {
        avatarImageView.backgroundColor = .clear
        avatarImageView.tintColor = AppTheme.primaryColor
        avatarImageView.contentMode = .scaleAspectFill
        avatarImageView.clipsToBounds = true
        avatarImageView.isUserInteractionEnabled = true
        avatarImageView.translatesAutoresizingMaskIntoConstraints = false

        let tap = UITapGestureRecognizer(
            target: self,
            action: #selector(showAvatarActionSheet)
        )
        avatarImageView.addGestureRecognizer(tap)

        view.addSubview(avatarImageView)

        NSLayoutConstraint.activate([
            avatarImageView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            avatarImageView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            avatarImageView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            avatarImageView.heightAnchor.constraint(equalTo: avatarImageView.widthAnchor),
        ])
    }

    private func refreshAvatar() {
        avatarImageView.image = AuthSessionManager.shared.avatarImage
            ?? AuthSessionManager.defaultAvatarImage
        avatarImageView.contentMode = .scaleAspectFill
    }

    // MARK: - 底部操作菜单

    @objc private func showAvatarActionSheet() {
        let sheet = UIAlertController(
            title: nil,
            message: nil,
            preferredStyle: .actionSheet
        )

        sheet.addAction(
            UIAlertAction(title: "拍照", style: .default) { [weak self] _ in
                self?.openImagePicker(sourceType: .camera)
            }
        )

        sheet.addAction(
            UIAlertAction(title: "从手机相册选择", style: .default) { [weak self] _ in
                self?.openPhotoLibraryPicker()
            }
        )

        if AuthSessionManager.shared.avatarImage != nil {
            sheet.addAction(
                UIAlertAction(title: "保存图片", style: .default) { [weak self] _ in
                    self?.saveCurrentAvatarToPhotos()
                }
            )
        }

        sheet.addAction(UIAlertAction(title: "取消", style: .cancel))

        if let popover = sheet.popoverPresentationController {
            popover.sourceView = view
            popover.sourceRect = CGRect(
                x: view.bounds.midX,
                y: view.bounds.maxY - 40,
                width: 1,
                height: 1
            )
        }

        present(sheet, animated: true)
    }

    private func openPhotoLibraryPicker() {
        var configuration = PHPickerConfiguration()
        configuration.selectionLimit = 1
        configuration.filter = .images

        let picker = PHPickerViewController(configuration: configuration)
        picker.delegate = self
        present(picker, animated: true)
    }

    private func openImagePicker(sourceType: UIImagePickerController.SourceType) {
        guard UIImagePickerController.isSourceTypeAvailable(sourceType) else {
            let message = sourceType == .camera
                ? "当前设备不支持拍照功能"
                : "无法访问手机相册"
            showTipAlert(message: message)
            return
        }

        let picker = UIImagePickerController()
        picker.sourceType = sourceType
        picker.allowsEditing = true
        picker.delegate = self
        present(picker, animated: true)
    }

    private func saveCurrentAvatarToPhotos() {
        guard let image = AuthSessionManager.shared.avatarImage else {
            return
        }

        UIImageWriteToSavedPhotosAlbum(
            image,
            self,
            #selector(handleImageSaved(_:didFinishSavingWithError:contextInfo:)),
            nil
        )
    }

    @objc private func handleImageSaved(
        _: UIImage,
        didFinishSavingWithError error: Error?,
        contextInfo _: UnsafeRawPointer
    ) {
        if error != nil {
            showTipAlert(message: "保存失败，请检查相册权限设置")
        } else {
            showTipAlert(message: "已保存到系统相册")
        }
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

// MARK: - UIImagePickerControllerDelegate & UINavigationControllerDelegate

extension ProfileAvatarViewController:
    UIImagePickerControllerDelegate,
    UINavigationControllerDelegate
{
    func imagePickerController(
        _ picker: UIImagePickerController,
        didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
    ) {
        let selectedImage = (info[.editedImage] as? UIImage)
            ?? (info[.originalImage] as? UIImage)

        picker.dismiss(animated: true) { [weak self] in
            guard let self, let image = selectedImage else {
                return
            }

            AuthSessionManager.shared.saveAvatar(image)
            self.refreshAvatar()
        }
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true)
    }
}

// MARK: - PHPickerViewControllerDelegate

extension ProfileAvatarViewController: PHPickerViewControllerDelegate {
    func picker(
        _ picker: PHPickerViewController,
        didFinishPicking results: [PHPickerResult]
    ) {
        picker.dismiss(animated: true)

        guard let itemProvider = results.first?.itemProvider,
              itemProvider.canLoadObject(ofClass: UIImage.self)
        else {
            return
        }

        itemProvider.loadObject(ofClass: UIImage.self) { [weak self] object, _ in
            guard let image = object as? UIImage else {
                return
            }

            let squareImage = Self.centerCroppedSquare(from: image)

            DispatchQueue.main.async {
                guard let self else { return }
                AuthSessionManager.shared.saveAvatar(squareImage)
                self.refreshAvatar()
            }
        }
    }

    /// 将选中的图片居中裁切为正方形，保证头像展示比例一致
    private static func centerCroppedSquare(from image: UIImage) -> UIImage {
        let side = min(image.size.width, image.size.height)
        guard side > 0 else { return image }

        let targetSide = min(side, 600)
        let scale = targetSide / side
        let drawSize = CGSize(
            width: image.size.width * scale,
            height: image.size.height * scale
        )
        let origin = CGPoint(
            x: (targetSide - drawSize.width) / 2,
            y: (targetSide - drawSize.height) / 2
        )

        let renderer = UIGraphicsImageRenderer(
            size: CGSize(width: targetSide, height: targetSide)
        )
        return renderer.image { _ in
            image.draw(in: CGRect(origin: origin, size: drawSize))
        }
    }
}
