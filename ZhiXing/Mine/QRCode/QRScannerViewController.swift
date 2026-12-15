//
//  QRScannerViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/11.
//

import AVFoundation
import CoreImage
import PhotosUI
import UIKit

/// 沉浸式二维码 / 条形码扫描控制器
final class QRScannerViewController: UIViewController {
    // MARK: - 回调（返回给调用方页面处理跳转）

    /// 扫描到网址并选择「直接打开」
    var onOpenWebsite: ((String) -> Void)?

    /// 扫描到网址并选择「添加到网址管理」
    var onAddWebsite: ((String) -> Void)?

    // MARK: - 相机与会话

    private let sessionQueue = DispatchQueue(label: "com.zhixing.qrscanner.session")
    private var captureSession: AVCaptureSession?
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var isSessionConfigured = false
    private var isHandlingResult = false
    private var isTorchOn = false

    // MARK: - 页面组件

    private let previewContainerView = UIView()
    private let maskLayer = CAShapeLayer()
    private let scanFrameView = UIView()
    private let scanLineView = UIView()
    private let scanLineGradient = CAGradientLayer()

    private let closeButton = UIButton(type: .system)
    private let titleLabel = UILabel()
    private let hintLabel = UILabel()

    private let statusContainerView = UIView()
    private let statusMessageLabel = UILabel()
    private let statusActionButton = UIButton(type: .system)

    private let torchButton = UIButton(type: .system)
    private let torchCaptionLabel = UILabel()
    private let albumButton = UIButton(type: .system)
    private let albumCaptionLabel = UILabel()

    private let scanBoxSize: CGFloat = 240

    // MARK: - 状态栏样式

    override var preferredStatusBarStyle: UIStatusBarStyle {
        .lightContent
    }

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = UIColor(red: 14 / 255.0, green: 13 / 255.0, blue: 20 / 255.0, alpha: 1)
        setupPreviewAndOverlay()
        setupTopBar()
        setupBottomTools()
        setupStatusOverlay()
        checkCameraPermissionAndSetup()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
        startScanLineAnimation()
        if isSessionConfigured, !isHandlingResult {
            startCaptureSession()
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        setTorch(on: false)
        stopCaptureSession()
        stopScanLineAnimation()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = previewContainerView.bounds
        scanLineGradient.frame = scanLineView.bounds
        updateOverlayMask()
    }

    // MARK: - 界面搭建

    private func setupPreviewAndOverlay() {
        previewContainerView.backgroundColor = .clear
        previewContainerView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(previewContainerView)

        maskLayer.fillRule = .evenOdd
        maskLayer.fillColor = UIColor.black.withAlphaComponent(0.52).cgColor
        view.layer.addSublayer(maskLayer)

        scanFrameView.backgroundColor = .clear
        scanFrameView.layer.cornerRadius = 18
        scanFrameView.clipsToBounds = true
        scanFrameView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scanFrameView)

        addCornerBrackets(to: scanFrameView)

        scanLineView.translatesAutoresizingMaskIntoConstraints = false
        scanLineGradient.colors = [
            UIColor.clear.cgColor,
            UIColor(red: 182 / 255.0, green: 167 / 255.0, blue: 230 / 255.0, alpha: 0.9).cgColor,
            UIColor.white.cgColor,
            UIColor(red: 182 / 255.0, green: 167 / 255.0, blue: 230 / 255.0, alpha: 0.9).cgColor,
            UIColor.clear.cgColor,
        ]
        scanLineGradient.startPoint = CGPoint(x: 0, y: 0.5)
        scanLineGradient.endPoint = CGPoint(x: 1, y: 0.5)
        scanLineView.layer.addSublayer(scanLineGradient)
        scanFrameView.addSubview(scanLineView)

        hintLabel.text = "将二维码 / 条形码放入框内，即可自动扫描"
        hintLabel.font = .systemFont(ofSize: 13)
        hintLabel.textColor = UIColor.white.withAlphaComponent(0.82)
        hintLabel.textAlignment = .center
        hintLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(hintLabel)

        NSLayoutConstraint.activate([
            previewContainerView.topAnchor.constraint(equalTo: view.topAnchor),
            previewContainerView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            previewContainerView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            previewContainerView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            scanFrameView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            scanFrameView.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -36),
            scanFrameView.widthAnchor.constraint(equalToConstant: scanBoxSize),
            scanFrameView.heightAnchor.constraint(equalToConstant: scanBoxSize),

            scanLineView.topAnchor.constraint(equalTo: scanFrameView.topAnchor, constant: 12),
            scanLineView.leadingAnchor.constraint(equalTo: scanFrameView.leadingAnchor, constant: 12),
            scanLineView.trailingAnchor.constraint(equalTo: scanFrameView.trailingAnchor, constant: -12),
            scanLineView.heightAnchor.constraint(equalToConstant: 2.5),

            hintLabel.topAnchor.constraint(equalTo: scanFrameView.bottomAnchor, constant: 22),
            hintLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            hintLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
        ])
    }

    private func addCornerBrackets(to container: UIView) {
        let color = UIColor(red: 154 / 255.0, green: 139 / 255.0, blue: 199 / 255.0, alpha: 1)
        let length: CGFloat = 24
        let thickness: CGFloat = 3.5

        func makeBar() -> UIView {
            let bar = UIView()
            bar.backgroundColor = color
            bar.layer.cornerRadius = thickness / 2
            bar.translatesAutoresizingMaskIntoConstraints = false
            container.addSubview(bar)
            return bar
        }

        let tlH = makeBar()
        let tlV = makeBar()
        let trH = makeBar()
        let trV = makeBar()
        let blH = makeBar()
        let blV = makeBar()
        let brH = makeBar()
        let brV = makeBar()

        NSLayoutConstraint.activate([
            tlH.topAnchor.constraint(equalTo: container.topAnchor),
            tlH.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            tlH.widthAnchor.constraint(equalToConstant: length),
            tlH.heightAnchor.constraint(equalToConstant: thickness),

            tlV.topAnchor.constraint(equalTo: container.topAnchor),
            tlV.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            tlV.widthAnchor.constraint(equalToConstant: thickness),
            tlV.heightAnchor.constraint(equalToConstant: length),

            trH.topAnchor.constraint(equalTo: container.topAnchor),
            trH.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            trH.widthAnchor.constraint(equalToConstant: length),
            trH.heightAnchor.constraint(equalToConstant: thickness),

            trV.topAnchor.constraint(equalTo: container.topAnchor),
            trV.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            trV.widthAnchor.constraint(equalToConstant: thickness),
            trV.heightAnchor.constraint(equalToConstant: length),

            blH.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            blH.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            blH.widthAnchor.constraint(equalToConstant: length),
            blH.heightAnchor.constraint(equalToConstant: thickness),

            blV.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            blV.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            blV.widthAnchor.constraint(equalToConstant: thickness),
            blV.heightAnchor.constraint(equalToConstant: length),

            brH.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            brH.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            brH.widthAnchor.constraint(equalToConstant: length),
            brH.heightAnchor.constraint(equalToConstant: thickness),

            brV.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            brV.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            brV.widthAnchor.constraint(equalToConstant: thickness),
            brV.heightAnchor.constraint(equalToConstant: length),
        ])
    }

    private func setupTopBar() {
        let closeConfig = UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)
        closeButton.setImage(UIImage(systemName: "xmark", withConfiguration: closeConfig), for: .normal)
        closeButton.tintColor = .white
        closeButton.backgroundColor = UIColor.white.withAlphaComponent(0.16)
        closeButton.layer.cornerRadius = 18
        closeButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        closeButton.translatesAutoresizingMaskIntoConstraints = false

        titleLabel.text = "扫一扫"
        titleLabel.font = .systemFont(ofSize: 17, weight: .semibold)
        titleLabel.textColor = .white
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(closeButton)
        view.addSubview(titleLabel)

        NSLayoutConstraint.activate([
            closeButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            closeButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            closeButton.widthAnchor.constraint(equalToConstant: 36),
            closeButton.heightAnchor.constraint(equalToConstant: 36),

            titleLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            titleLabel.centerYAnchor.constraint(equalTo: closeButton.centerYAnchor),
        ])
    }

    private func setupBottomTools() {
        configureCircleToolButton(
            torchButton,
            symbolName: "flashlight.off.fill",
            action: #selector(torchTapped)
        )
        torchCaptionLabel.text = "轻触照亮"
        torchCaptionLabel.font = .systemFont(ofSize: 12)
        torchCaptionLabel.textColor = UIColor.white.withAlphaComponent(0.84)
        torchCaptionLabel.textAlignment = .center
        torchCaptionLabel.translatesAutoresizingMaskIntoConstraints = false

        configureCircleToolButton(
            albumButton,
            symbolName: "photo.on.rectangle",
            action: #selector(albumTapped)
        )
        albumCaptionLabel.text = "相册"
        albumCaptionLabel.font = .systemFont(ofSize: 12)
        albumCaptionLabel.textColor = UIColor.white.withAlphaComponent(0.84)
        albumCaptionLabel.textAlignment = .center
        albumCaptionLabel.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(torchButton)
        view.addSubview(torchCaptionLabel)
        view.addSubview(albumButton)
        view.addSubview(albumCaptionLabel)

        NSLayoutConstraint.activate([
            torchButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 58),
            torchButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -52),
            torchButton.widthAnchor.constraint(equalToConstant: 56),
            torchButton.heightAnchor.constraint(equalToConstant: 56),

            torchCaptionLabel.topAnchor.constraint(equalTo: torchButton.bottomAnchor, constant: 8),
            torchCaptionLabel.centerXAnchor.constraint(equalTo: torchButton.centerXAnchor),

            albumButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -58),
            albumButton.bottomAnchor.constraint(equalTo: torchButton.bottomAnchor),
            albumButton.widthAnchor.constraint(equalToConstant: 56),
            albumButton.heightAnchor.constraint(equalToConstant: 56),

            albumCaptionLabel.topAnchor.constraint(equalTo: albumButton.bottomAnchor, constant: 8),
            albumCaptionLabel.centerXAnchor.constraint(equalTo: albumButton.centerXAnchor),
        ])
    }

    private func configureCircleToolButton(_ button: UIButton, symbolName: String, action: Selector) {
        let config = UIImage.SymbolConfiguration(pointSize: 21, weight: .regular)
        button.setImage(UIImage(systemName: symbolName, withConfiguration: config), for: .normal)
        button.tintColor = .white
        button.backgroundColor = UIColor.white.withAlphaComponent(0.16)
        button.layer.cornerRadius = 28
        button.addTarget(self, action: action, for: .touchUpInside)
        button.translatesAutoresizingMaskIntoConstraints = false
    }

    private func setupStatusOverlay() {
        statusContainerView.isHidden = true
        statusContainerView.translatesAutoresizingMaskIntoConstraints = false

        statusMessageLabel.font = .systemFont(ofSize: 14)
        statusMessageLabel.textColor = UIColor.white.withAlphaComponent(0.86)
        statusMessageLabel.textAlignment = .center
        statusMessageLabel.numberOfLines = 0
        statusMessageLabel.translatesAutoresizingMaskIntoConstraints = false

        statusActionButton.setTitle("前往系统设置", for: .normal)
        statusActionButton.setTitleColor(.white, for: .normal)
        statusActionButton.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
        statusActionButton.backgroundColor = AppTheme.primaryColor
        statusActionButton.layer.cornerRadius = 10
        statusActionButton.applyContentInsets(UIEdgeInsets(top: 10, left: 20, bottom: 10, right: 20))
        statusActionButton.addTarget(self, action: #selector(openSystemSettingsTapped), for: .touchUpInside)
        statusActionButton.translatesAutoresizingMaskIntoConstraints = false

        statusContainerView.addSubview(statusMessageLabel)
        statusContainerView.addSubview(statusActionButton)
        view.addSubview(statusContainerView)

        NSLayoutConstraint.activate([
            statusContainerView.centerXAnchor.constraint(equalTo: scanFrameView.centerXAnchor),
            statusContainerView.centerYAnchor.constraint(equalTo: scanFrameView.centerYAnchor),
            statusContainerView.widthAnchor.constraint(equalToConstant: scanBoxSize - 24),

            statusMessageLabel.topAnchor.constraint(equalTo: statusContainerView.topAnchor),
            statusMessageLabel.leadingAnchor.constraint(equalTo: statusContainerView.leadingAnchor),
            statusMessageLabel.trailingAnchor.constraint(equalTo: statusContainerView.trailingAnchor),

            statusActionButton.topAnchor.constraint(equalTo: statusMessageLabel.bottomAnchor, constant: 14),
            statusActionButton.centerXAnchor.constraint(equalTo: statusContainerView.centerXAnchor),
            statusActionButton.bottomAnchor.constraint(equalTo: statusContainerView.bottomAnchor),
        ])
    }

    private func updateOverlayMask() {
        let fullPath = UIBezierPath(rect: view.bounds)
        let cutoutPath = UIBezierPath(roundedRect: scanFrameView.frame, cornerRadius: 18)
        fullPath.append(cutoutPath)
        maskLayer.path = fullPath.cgPath
    }

    // MARK: - 扫描线动画

    private func startScanLineAnimation() {
        scanLineView.layer.removeAnimation(forKey: "scanLineMove")
        let animation = CABasicAnimation(keyPath: "transform.translation.y")
        animation.fromValue = 0
        animation.toValue = scanBoxSize - 26
        animation.duration = 2.0
        animation.repeatCount = .infinity
        animation.autoreverses = true
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        scanLineView.layer.add(animation, forKey: "scanLineMove")
    }

    private func stopScanLineAnimation() {
        scanLineView.layer.removeAnimation(forKey: "scanLineMove")
    }

    // MARK: - 相机权限与会话配置

    private func checkCameraPermissionAndSetup() {
        guard AVCaptureDevice.default(for: .video) != nil else {
            showStatusOverlay(
                message: "当前设备不支持相机\n可点击右下角「相册」识别二维码",
                showSettingsButton: false
            )
            return
        }

        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configureCaptureSession()

        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    if granted {
                        self?.configureCaptureSession()
                    } else {
                        self?.showStatusOverlay(
                            message: "未开启相机权限\n请在系统设置中允许访问相机，或使用相册识码",
                            showSettingsButton: true
                        )
                    }
                }
            }

        default:
            showStatusOverlay(
                message: "未开启相机权限\n请在系统设置中允许访问相机，或使用相册识码",
                showSettingsButton: true
            )
        }
    }

    private func showStatusOverlay(message: String, showSettingsButton: Bool) {
        statusContainerView.isHidden = false
        statusMessageLabel.text = message
        statusActionButton.isHidden = !showSettingsButton
        scanLineView.isHidden = true
    }

    private func configureCaptureSession() {
        sessionQueue.async { [weak self] in
            guard let self else { return }

            let session = AVCaptureSession()
            session.beginConfiguration()

            guard let device = AVCaptureDevice.default(for: .video),
                  let input = try? AVCaptureDeviceInput(device: device),
                  session.canAddInput(input)
            else {
                session.commitConfiguration()
                DispatchQueue.main.async {
                    self.showStatusOverlay(
                        message: "无法启动相机，请使用右下角相册识码",
                        showSettingsButton: false
                    )
                }
                return
            }

            session.addInput(input)

            let metadataOutput = AVCaptureMetadataOutput()
            guard session.canAddOutput(metadataOutput) else {
                session.commitConfiguration()
                return
            }

            session.addOutput(metadataOutput)
            metadataOutput.setMetadataObjectsDelegate(self, queue: .main)

            let desiredTypes: [AVMetadataObject.ObjectType] = [
                .qr, .ean8, .ean13, .code128, .code39, .code93, .upce, .pdf417, .aztec,
            ]
            metadataOutput.metadataObjectTypes = desiredTypes.filter {
                metadataOutput.availableMetadataObjectTypes.contains($0)
            }

            session.commitConfiguration()

            self.captureSession = session
            self.isSessionConfigured = true

            DispatchQueue.main.async {
                let preview = AVCaptureVideoPreviewLayer(session: session)
                preview.videoGravity = .resizeAspectFill
                preview.frame = self.previewContainerView.bounds
                self.previewContainerView.layer.insertSublayer(preview, at: 0)
                self.previewLayer = preview
                self.statusContainerView.isHidden = true
                self.scanLineView.isHidden = false
            }

            session.startRunning()
        }
    }

    private func startCaptureSession() {
        sessionQueue.async { [weak self] in
            guard let session = self?.captureSession, !session.isRunning else { return }
            session.startRunning()
        }
    }

    private func stopCaptureSession() {
        sessionQueue.async { [weak self] in
            guard let session = self?.captureSession, session.isRunning else { return }
            session.stopRunning()
        }
    }

    // MARK: - 交互事件

    @objc private func closeTapped() {
        dismiss(animated: true)
    }

    @objc private func openSystemSettingsTapped() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    @objc private func torchTapped() {
        setTorch(on: !isTorchOn)
    }

    private func setTorch(on: Bool) {
        guard let device = AVCaptureDevice.default(for: .video),
              device.hasTorch
        else {
            if on {
                showToast("当前设备不支持手电筒")
            }
            return
        }

        do {
            try device.lockForConfiguration()
            device.torchMode = on ? .on : .off
            device.unlockForConfiguration()

            isTorchOn = on
            let symbol = on ? "flashlight.on.fill" : "flashlight.off.fill"
            let config = UIImage.SymbolConfiguration(pointSize: 21, weight: .regular)
            torchButton.setImage(UIImage(systemName: symbol, withConfiguration: config), for: .normal)
            torchButton.backgroundColor = on
                ? AppTheme.primaryColor
                : UIColor.white.withAlphaComponent(0.16)
            torchCaptionLabel.text = on ? "轻触关闭" : "轻触照亮"
        } catch {
            // 忽略硬件锁定失败
        }
    }

    @objc private func albumTapped() {
        var config = PHPickerConfiguration(photoLibrary: .shared())
        config.filter = .images
        config.selectionLimit = 1

        let picker = PHPickerViewController(configuration: config)
        picker.delegate = self
        present(picker, animated: true)
    }

    // MARK: - 结果处理

    private func handleScannedText(_ rawText: String) {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isHandlingResult else { return }

        isHandlingResult = true
        stopCaptureSession()
        setTorch(on: false)

        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)

        let resultSheet = QRScanResultSheetViewController(scannedText: trimmed)
        resultSheet.onOpenURL = { [weak self] urlString in
            guard let self else { return }
            self.dismiss(animated: true) {
                self.onOpenWebsite?(urlString)
            }
        }
        resultSheet.onAddWebsite = { [weak self] urlString in
            guard let self else { return }
            self.dismiss(animated: true) {
                self.onAddWebsite?(urlString)
            }
        }
        resultSheet.onContinueScan = { [weak self] in
            self?.resumeScanning()
        }
        resultSheet.onDismissWithoutAction = { [weak self] in
            self?.resumeScanning()
        }

        if let sheet = resultSheet.sheetPresentationController {
            sheet.detents = [.medium()]
            sheet.prefersGrabberVisible = true
            sheet.preferredCornerRadius = 22
        }

        present(resultSheet, animated: true)
    }

    private func resumeScanning() {
        isHandlingResult = false
        if isSessionConfigured {
            startCaptureSession()
        }
    }

    private func detectQRCode(in image: UIImage) -> String? {
        guard let ciImage = CIImage(image: image),
              let detector = CIDetector(
                  ofType: CIDetectorTypeQRCode,
                  context: nil,
                  options: [CIDetectorAccuracy: CIDetectorAccuracyHigh]
              )
        else {
            return nil
        }

        let features = detector.features(in: ciImage)
        for feature in features {
            if let qrFeature = feature as? CIQRCodeFeature,
               let message = qrFeature.messageString,
               !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            {
                return message
            }
        }
        return nil
    }

    private func showToast(_ message: String) {
        let label = UILabel()
        label.text = "  \(message)  "
        label.font = .systemFont(ofSize: 13, weight: .medium)
        label.textColor = .white
        label.backgroundColor = UIColor.black.withAlphaComponent(0.78)
        label.textAlignment = .center
        label.layer.cornerRadius = 17
        label.clipsToBounds = true
        label.alpha = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(label)

        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            label.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 60),
            label.heightAnchor.constraint(equalToConstant: 34),
        ])

        UIView.animate(withDuration: 0.2) {
            label.alpha = 1
        } completion: { _ in
            UIView.animate(withDuration: 0.25, delay: 1.5) {
                label.alpha = 0
            } completion: { _ in
                label.removeFromSuperview()
            }
        }
    }
}

// MARK: - AVCaptureMetadataOutputObjectsDelegate

extension QRScannerViewController: AVCaptureMetadataOutputObjectsDelegate {
    func metadataOutput(
        _: AVCaptureMetadataOutput,
        didOutput metadataObjects: [AVMetadataObject],
        from _: AVCaptureConnection
    ) {
        guard !isHandlingResult,
              let firstObject = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
              let stringValue = firstObject.stringValue
        else {
            return
        }

        handleScannedText(stringValue)
    }
}

// MARK: - PHPickerViewControllerDelegate

extension QRScannerViewController: PHPickerViewControllerDelegate {
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)

        guard let provider = results.first?.itemProvider,
              provider.canLoadObject(ofClass: UIImage.self)
        else {
            return
        }

        provider.loadObject(ofClass: UIImage.self) { [weak self] object, _ in
            guard let self, let image = object as? UIImage else { return }
            let detected = self.detectQRCode(in: image)

            DispatchQueue.main.async {
                if let detected {
                    self.handleScannedText(detected)
                } else {
                    self.showToast("未在图片中识别到二维码")
                }
            }
        }
    }
}

// MARK: - 扫码目标识别（支付宝 / 微信 / QQ / 普通网页 / 文本）

private enum QRScannedTarget {
    case alipay(raw: String, launchURL: URL)
    case wechat(raw: String, directSchemeURL: URL?)
    case qq(raw: String, launchURL: URL)
    case webURL(String)
    case plainText(String)

    static func classify(_ text: String) -> QRScannedTarget {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let lowered = trimmed.lowercased()

        // 1. 支付宝（alipays://、alipay://、alipayqr:// 或 alipay.com / alipay.com.cn 域名）
        if lowered.hasPrefix("alipays://") || lowered.hasPrefix("alipay://") || lowered.hasPrefix("alipayqr://") {
            let direct = URL(string: trimmed)
                ?? URL(string: trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")
            if let direct {
                return .alipay(raw: trimmed, launchURL: direct)
            }
        }

        // 2. QQ 自定义协议（mqq://、mqqapi://、mqqwpa://、tim://）
        if lowered.hasPrefix("mqq://")
            || lowered.hasPrefix("mqqapi://")
            || lowered.hasPrefix("mqqwpa://")
            || lowered.hasPrefix("tim://")
        {
            if let direct = URL(string: trimmed) {
                return .qq(raw: trimmed, launchURL: direct)
            }
        }

        if let url = URL(string: trimmed),
           let scheme = url.scheme?.lowercased(),
           scheme == "http" || scheme == "https",
           let host = url.host?.lowercased()
        {
            if isAlipayHost(host), let launchURL = makeAlipayQRCodeLaunchURL(for: trimmed) {
                return .alipay(raw: trimmed, launchURL: launchURL)
            }
            if isWeChatHost(host) {
                return .wechat(raw: trimmed, directSchemeURL: nil)
            }
            if isQQHost(host), let launchURL = makeQQForwardLaunchURL(for: trimmed) {
                return .qq(raw: trimmed, launchURL: launchURL)
            }
            return .webURL(trimmed)
        }

        // 3. 微信自定义协议（weixin://、wechat://、wxp:// 收款码）
        if lowered.hasPrefix("weixin://") || lowered.hasPrefix("wechat://") {
            return .wechat(raw: trimmed, directSchemeURL: URL(string: trimmed))
        }
        if lowered.hasPrefix("wxp://") {
            return .wechat(raw: trimmed, directSchemeURL: nil)
        }

        return .plainText(trimmed)
    }

    private static func isAlipayHost(_ host: String) -> Bool {
        host == "alipay.com"
            || host.hasSuffix(".alipay.com")
            || host == "alipay.com.cn"
            || host.hasSuffix(".alipay.com.cn")
            || host == "alipayobjects.com"
            || host.hasSuffix(".alipayobjects.com")
    }

    private static func isWeChatHost(_ host: String) -> Bool {
        let exactOrSuffix = [
            "weixin.qq.com",
            "wechat.com",
            "wx.qq.com",
            "wx.tenpay.com",
            "weixin110.qq.com",
        ]
        return exactOrSuffix.contains { host == $0 || host.hasSuffix(".\($0)") }
    }

    private static func isQQHost(_ host: String) -> Bool {
        let exactOrSuffix = [
            "txz.qq.com",
            "qm.qq.com",
            "qun.qq.com",
            "jq.qq.com",
            "ti.qq.com",
            "q.qq.com",
            "i.qianbao.qq.com",
            "qpay.qq.com",
            "ptlogin2.qq.com",
        ]
        return exactOrSuffix.contains { host == $0 || host.hasSuffix(".\($0)") }
    }

    /// QQ 内置浏览器/扫码跳转 Scheme（使用 base64 编码的 url_prefix）
    private static func makeQQForwardLaunchURL(for rawURL: String) -> URL? {
        guard let data = rawURL.data(using: .utf8) else { return URL(string: "mqq://") }
        let base64 = data.base64EncodedString()
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "+/=")
        guard let encoded = base64.addingPercentEncoding(withAllowedCharacters: allowed) else {
            return URL(string: "mqq://")
        }
        return URL(string: "mqqapi://forward/url?url_prefix=\(encoded)&version=1&src_type=web")
    }

    /// 支付宝官方扫码落地 Scheme，可直接拉起支付宝识别收款码、商家码及 H5 链接
    private static func makeAlipayQRCodeLaunchURL(for rawURL: String) -> URL? {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&=?+#/%")
        guard let encoded = rawURL.addingPercentEncoding(withAllowedCharacters: allowed) else { return nil }
        return URL(string: "alipays://platformapi/startapp?saId=10000007&qrcode=\(encoded)")
    }

    var isHTTPURL: Bool {
        let lower = rawText.lowercased()
        return lower.hasPrefix("http://") || lower.hasPrefix("https://")
    }

    var rawText: String {
        switch self {
        case let .alipay(raw, _), let .wechat(raw, _), let .qq(raw, _), let .webURL(raw), let .plainText(raw):
            return raw
        }
    }
}

// MARK: - 扫描结果半屏卡片

private final class QRScanResultSheetViewController: UIViewController {
    private let scannedText: String
    private let target: QRScannedTarget
    private var didTriggerNavigationAction = false

    var onOpenURL: ((String) -> Void)?
    var onAddWebsite: ((String) -> Void)?
    var onContinueScan: (() -> Void)?
    var onDismissWithoutAction: (() -> Void)?

    init(scannedText: String) {
        self.scannedText = scannedText
        target = QRScannedTarget.classify(scannedText)
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) 尚未实现")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = SettingsStyle.cardBackgroundColor
        setupUI()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isBeingDismissed, !didTriggerNavigationAction {
            onDismissWithoutAction?()
        }
    }

    private func setupUI() {
        let badgeColor: UIColor
        let badgeText: String
        let primaryTitle: String
        let primaryBg: UIColor
        let leftTitle: String
        let rightTitle: String

        switch target {
        case .alipay:
            badgeColor = UIColor(red: 0.09, green: 0.47, blue: 1.0, alpha: 1)
            badgeText = "  识别到支付宝二维码  "
            primaryTitle = "在支付宝中打开"
            primaryBg = badgeColor
            leftTitle = target.isHTTPURL ? "应用内打开网页" : "复制内容"
            rightTitle = "复制链接"
        case let .wechat(_, directSchemeURL):
            badgeColor = UIColor(red: 0.03, green: 0.76, blue: 0.38, alpha: 1)
            badgeText = "  识别到微信二维码  "
            primaryTitle = directSchemeURL != nil ? "在微信中打开" : "复制并打开微信"
            primaryBg = badgeColor
            leftTitle = target.isHTTPURL ? "应用内打开网页" : "打开微信扫一扫"
            rightTitle = "复制链接"
        case .qq:
            badgeColor = UIColor(red: 0.07, green: 0.72, blue: 0.96, alpha: 1)
            badgeText = "  识别到QQ二维码  "
            primaryTitle = "在QQ中打开"
            primaryBg = badgeColor
            leftTitle = target.isHTTPURL ? "应用内打开网页" : "复制内容"
            rightTitle = "复制链接"
        case .webURL:
            badgeColor = AppTheme.primaryColor
            badgeText = "  识别到网址链接  "
            primaryTitle = "直接打开网页"
            primaryBg = AppTheme.primaryColor
            leftTitle = "添加到网址管理"
            rightTitle = "复制链接"
        case .plainText:
            badgeColor = AppTheme.primaryColor
            badgeText = "  识别到文本内容  "
            primaryTitle = "复制全部内容"
            primaryBg = AppTheme.primaryColor
            leftTitle = "记入首页待办"
            rightTitle = "继续扫描"
        }

        let badgeLabel = UILabel()
        badgeLabel.text = badgeText
        badgeLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        badgeLabel.textColor = badgeColor
        badgeLabel.backgroundColor = badgeColor.withAlphaComponent(0.12)
        badgeLabel.layer.cornerRadius = 12
        badgeLabel.clipsToBounds = true
        badgeLabel.translatesAutoresizingMaskIntoConstraints = false

        let contentBox = UIView()
        contentBox.backgroundColor = .tertiarySystemGroupedBackground
        contentBox.layer.cornerRadius = 12
        contentBox.translatesAutoresizingMaskIntoConstraints = false

        let contentTextView = UITextView()
        contentTextView.text = scannedText
        contentTextView.font = .systemFont(ofSize: 15)
        contentTextView.textColor = .label
        contentTextView.backgroundColor = .clear
        contentTextView.isEditable = false
        contentTextView.textContainerInset = UIEdgeInsets(top: 12, left: 10, bottom: 12, right: 10)
        contentTextView.translatesAutoresizingMaskIntoConstraints = false
        contentBox.addSubview(contentTextView)

        let primaryButton = UIButton(type: .system)
        primaryButton.setTitle(primaryTitle, for: .normal)
        primaryButton.setTitleColor(.white, for: .normal)
        primaryButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        primaryButton.backgroundColor = primaryBg
        primaryButton.layer.cornerRadius = 12
        primaryButton.addTarget(self, action: #selector(primaryTapped), for: .touchUpInside)
        primaryButton.translatesAutoresizingMaskIntoConstraints = false

        let leftSecondary = makeSecondaryButton(
            title: leftTitle,
            action: #selector(leftSecondaryTapped)
        )
        let rightSecondary = makeSecondaryButton(
            title: rightTitle,
            action: #selector(rightSecondaryTapped)
        )

        let secondaryStack = UIStackView(arrangedSubviews: [leftSecondary, rightSecondary])
        secondaryStack.axis = .horizontal
        secondaryStack.distribution = .fillEqually
        secondaryStack.spacing = 10
        secondaryStack.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(badgeLabel)
        view.addSubview(contentBox)
        view.addSubview(primaryButton)
        view.addSubview(secondaryStack)

        NSLayoutConstraint.activate([
            badgeLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 22),
            badgeLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            badgeLabel.heightAnchor.constraint(equalToConstant: 24),

            contentBox.topAnchor.constraint(equalTo: badgeLabel.bottomAnchor, constant: 12),
            contentBox.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            contentBox.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            contentBox.heightAnchor.constraint(equalToConstant: 112),

            contentTextView.topAnchor.constraint(equalTo: contentBox.topAnchor),
            contentTextView.leadingAnchor.constraint(equalTo: contentBox.leadingAnchor),
            contentTextView.trailingAnchor.constraint(equalTo: contentBox.trailingAnchor),
            contentTextView.bottomAnchor.constraint(equalTo: contentBox.bottomAnchor),

            primaryButton.topAnchor.constraint(equalTo: contentBox.bottomAnchor, constant: 18),
            primaryButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            primaryButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            primaryButton.heightAnchor.constraint(equalToConstant: 48),

            secondaryStack.topAnchor.constraint(equalTo: primaryButton.bottomAnchor, constant: 10),
            secondaryStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            secondaryStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            secondaryStack.heightAnchor.constraint(equalToConstant: 44),
        ])
    }

    private func makeSecondaryButton(title: String, action: Selector) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.setTitleColor(.label, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 14, weight: .medium)
        button.backgroundColor = .tertiarySystemGroupedBackground
        button.layer.cornerRadius = 12
        button.addTarget(self, action: action, for: .touchUpInside)
        return button
    }

    @objc private func primaryTapped() {
        switch target {
        case let .alipay(_, launchURL):
            openExternalApp(launchURL, appName: "支付宝")
        case let .wechat(raw, directSchemeURL):
            if let directSchemeURL {
                openExternalApp(directSchemeURL, appName: "微信")
            } else {
                // iOS 微信未向第三方开放直接传入外部 HTTPS 链接的通用 Scheme，先复制链接再拉起微信
                UIPasteboard.general.string = raw
                if let wxURL = URL(string: "weixin://") {
                    openExternalApp(wxURL, appName: "微信")
                }
            }
        case let .qq(raw, launchURL):
            UIPasteboard.general.string = raw
            openExternalApp(launchURL, appName: "QQ", fallbackURL: URL(string: "mqq://"))
        case .webURL:
            didTriggerNavigationAction = true
            let text = scannedText
            dismiss(animated: true) { [weak self] in
                self?.onOpenURL?(text)
            }
        case .plainText:
            UIPasteboard.general.string = scannedText
            showCopiedAndClose(message: "已复制到剪贴板")
        }
    }

    @objc private func leftSecondaryTapped() {
        switch target {
        case .alipay, .qq:
            if target.isHTTPURL {
                didTriggerNavigationAction = true
                let text = scannedText
                dismiss(animated: true) { [weak self] in
                    self?.onOpenURL?(text)
                }
            } else {
                UIPasteboard.general.string = scannedText
                showCopiedAndClose(message: "已复制到剪贴板")
            }
        case .wechat:
            if target.isHTTPURL {
                didTriggerNavigationAction = true
                let text = scannedText
                dismiss(animated: true) { [weak self] in
                    self?.onOpenURL?(text)
                }
            } else if let scanURL = URL(string: "weixin://scanqrcode") {
                openExternalApp(scanURL, appName: "微信")
            }
        case .webURL:
            didTriggerNavigationAction = true
            let text = scannedText
            dismiss(animated: true) { [weak self] in
                self?.onAddWebsite?(text)
            }
        case .plainText:
            HomeTodoDataStore.shared.addItem(title: scannedText)
            showCopiedAndClose(message: "已记入首页今日待办")
        }
    }

    @objc private func rightSecondaryTapped() {
        switch target {
        case .alipay, .wechat, .qq, .webURL:
            UIPasteboard.general.string = scannedText
            showCopiedAndClose(message: "已复制链接")
        case .plainText:
            didTriggerNavigationAction = true
            dismiss(animated: true) { [weak self] in
                self?.onContinueScan?()
            }
        }
    }

    private func openExternalApp(_ url: URL, appName: String, fallbackURL: URL? = nil) {
        UIApplication.shared.open(url, options: [:]) { [weak self] success in
            guard let self else { return }
            if success {
                self.didTriggerNavigationAction = true
                self.dismiss(animated: true) { [weak self] in
                    self?.onContinueScan?()
                }
            } else if let fallbackURL, fallbackURL != url {
                self.openExternalApp(fallbackURL, appName: appName, fallbackURL: nil)
            } else {
                let alert = UIAlertController(
                    title: "无法打开\(appName)",
                    message: "请确认已安装\(appName)，或选择在应用内打开网页/复制链接。",
                    preferredStyle: .alert
                )
                alert.addAction(UIAlertAction(title: "知道了", style: .default))
                self.present(alert, animated: true)
            }
        }
    }

    private func showCopiedAndClose(message: String) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        present(alert, animated: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak self] in
            alert.dismiss(animated: true) {
                self?.didTriggerNavigationAction = true
                self?.dismiss(animated: true) {
                    self?.onContinueScan?()
                }
            }
        }
    }
}
