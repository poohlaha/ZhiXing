//
//  LoginViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/11.
//

import UIKit

/// 登录与生物识别验证页面
final class LoginViewController: UIViewController {
    /// 页面展示模式
    enum Mode {
        /// 手机号登录模式（仅展示手机号输入框与登录按钮）
        case phoneLogin

        /// 生物识别自动验证模式（验证失败或取消后自动切换至手机号登录）
        case biometricAuto
    }

    // MARK: - 回调

    /// 登录或验证成功回调（参数表示是否通过手机号登录完成，用于判断是否触发主界面生物识别引导）
    var onLoginSuccess: ((Bool) -> Void)?

    // MARK: - 状态

    private var mode: Mode
    private var hasTriggeredAutoBiometric = false

    // MARK: - 背景图层与装饰

    private let backgroundGradientLayer = CAGradientLayer()
    private let meshBackdropView = AppMeshBackdropView()
    private let topGlowView = UIView()
    private let bottomGlowView = UIView()

    // MARK: - 品牌头部

    private let brandIconContainer = UIView()
    private let brandIconImageView = UIImageView()
    private let appNameLabel = UILabel()
    private let sloganLabel = UILabel()

    // MARK: - 手机号登录卡片

    private let phoneCardView = UIView()
    private let phoneInputContainer = UIView()
    private let phoneTextField = UITextField()
    private let loginButton = UIButton(type: .system)

    // MARK: - 生物识别验证卡片

    private let biometricCardView = UIView()
    private let biometricIconContainer = UIView()
    private let biometricIconImageView = UIImageView()
    private let biometricTitleLabel = UILabel()
    private let biometricSubtitleLabel = UILabel()
    private let switchToPhoneButton = UIButton(type: .system)

    // MARK: - 底部隐私说明

    private let footerLabel = UILabel()

    // MARK: - 初始化

    init(mode: Mode) {
        self.mode = mode
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) 尚未实现")
    }

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()

        setupBackground()
        setupBrandHeader()
        setupPhoneLoginCard()
        setupBiometricCard()
        setupFooter()
        setupGestures()
        applyThemeColors()
        applyMode(animated: false)

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleGlassThemeChanged),
            name: AppGlassTheme.didChangeNotification,
            object: nil
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func handleGlassThemeChanged() {
        applyThemeColors()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()

        backgroundGradientLayer.frame = view.bounds
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)

        if mode == .biometricAuto, !hasTriggeredAutoBiometric {
            hasTriggeredAutoBiometric = true
            startBiometricAuthentication()
        }
    }

    override func traitCollectionDidChange(
        _ previousTraitCollection: UITraitCollection?
    ) {
        super.traitCollectionDidChange(previousTraitCollection)

        if traitCollection.hasDifferentColorAppearance(
            comparedTo: previousTraitCollection
        ) {
            applyThemeColors()
        }
    }

    // MARK: - 背景与装饰

    private func setupBackground() {
        backgroundGradientLayer.startPoint = CGPoint(x: 0.1, y: 0.0)
        backgroundGradientLayer.endPoint = CGPoint(x: 0.9, y: 1.0)
        view.layer.insertSublayer(backgroundGradientLayer, at: 0)

        meshBackdropView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(meshBackdropView)
        NSLayoutConstraint.activate([
            meshBackdropView.topAnchor.constraint(equalTo: view.topAnchor),
            meshBackdropView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            meshBackdropView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            meshBackdropView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        topGlowView.layer.cornerRadius = 130
        topGlowView.isUserInteractionEnabled = false
        topGlowView.translatesAutoresizingMaskIntoConstraints = false

        bottomGlowView.layer.cornerRadius = 150
        bottomGlowView.isUserInteractionEnabled = false
        bottomGlowView.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(topGlowView)
        view.addSubview(bottomGlowView)

        NSLayoutConstraint.activate([
            topGlowView.widthAnchor.constraint(equalToConstant: 260),
            topGlowView.heightAnchor.constraint(equalToConstant: 260),
            topGlowView.topAnchor.constraint(equalTo: view.topAnchor, constant: -80),
            topGlowView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: 70),

            bottomGlowView.widthAnchor.constraint(equalToConstant: 300),
            bottomGlowView.heightAnchor.constraint(equalToConstant: 300),
            bottomGlowView.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: 90),
            bottomGlowView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: -90),
        ])
    }

    // MARK: - 品牌头部

    private func setupBrandHeader() {
        brandIconContainer.backgroundColor = .clear
        brandIconContainer.layer.cornerRadius = 18
        brandIconContainer.layer.shadowColor = UIColor.black.cgColor
        brandIconContainer.layer.shadowOpacity = 0.14
        brandIconContainer.layer.shadowRadius = 12
        brandIconContainer.layer.shadowOffset = CGSize(width: 0, height: 6)
        brandIconContainer.translatesAutoresizingMaskIntoConstraints = false

        brandIconImageView.image = UIImage(named: "AppLogo")
        brandIconImageView.contentMode = .scaleAspectFill
        brandIconImageView.layer.cornerRadius = 18
        brandIconImageView.clipsToBounds = true
        brandIconImageView.translatesAutoresizingMaskIntoConstraints = false
        brandIconContainer.addSubview(brandIconImageView)

        appNameLabel.attributedText = NSAttributedString(
            string: AppConfig.appName,
            attributes: [
                .font: UIFont.systemFont(ofSize: 26, weight: .bold),
                .kern: 6,
            ]
        )
        appNameLabel.textColor = .label
        appNameLabel.textAlignment = .center
        appNameLabel.ignoresAppFontScaling = true
        appNameLabel.translatesAutoresizingMaskIntoConstraints = false

        sloganLabel.text = "知行合一，让信息触手可及"
        sloganLabel.font = .systemFont(ofSize: 13)
        sloganLabel.textColor = .secondaryLabel
        sloganLabel.textAlignment = .center
        sloganLabel.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(brandIconContainer)
        view.addSubview(appNameLabel)
        view.addSubview(sloganLabel)

        NSLayoutConstraint.activate([
            brandIconContainer.topAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.topAnchor,
                constant: 56
            ),
            brandIconContainer.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            brandIconContainer.widthAnchor.constraint(equalToConstant: 76),
            brandIconContainer.heightAnchor.constraint(equalToConstant: 76),

            brandIconImageView.topAnchor.constraint(equalTo: brandIconContainer.topAnchor),
            brandIconImageView.leadingAnchor.constraint(equalTo: brandIconContainer.leadingAnchor),
            brandIconImageView.trailingAnchor.constraint(equalTo: brandIconContainer.trailingAnchor),
            brandIconImageView.bottomAnchor.constraint(equalTo: brandIconContainer.bottomAnchor),

            appNameLabel.topAnchor.constraint(
                equalTo: brandIconContainer.bottomAnchor,
                constant: 16
            ),
            appNameLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),

            sloganLabel.topAnchor.constraint(
                equalTo: appNameLabel.bottomAnchor,
                constant: 8
            ),
            sloganLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
        ])
    }

    // MARK: - 手机号登录卡片

    private func setupPhoneLoginCard() {
        phoneCardView.layer.cornerRadius = 24
        phoneCardView.layer.borderWidth = 1
        phoneCardView.layer.shadowColor = UIColor.black.cgColor
        phoneCardView.layer.shadowOpacity = 0.08
        phoneCardView.layer.shadowRadius = 20
        phoneCardView.layer.shadowOffset = CGSize(width: 0, height: 8)
        phoneCardView.translatesAutoresizingMaskIntoConstraints = false

        let fieldTitleLabel = UILabel()
        fieldTitleLabel.text = "手机号"
        fieldTitleLabel.font = .systemFont(ofSize: 13, weight: .medium)
        fieldTitleLabel.textColor = .secondaryLabel
        fieldTitleLabel.translatesAutoresizingMaskIntoConstraints = false

        phoneInputContainer.layer.cornerRadius = 12
        phoneInputContainer.layer.borderWidth = 1
        phoneInputContainer.translatesAutoresizingMaskIntoConstraints = false

        let prefixLabel = UILabel()
        prefixLabel.text = "+86"
        prefixLabel.font = .systemFont(ofSize: 15, weight: .medium)
        prefixLabel.textColor = .secondaryLabel
        prefixLabel.setContentHuggingPriority(.required, for: .horizontal)
        prefixLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        prefixLabel.translatesAutoresizingMaskIntoConstraints = false

        let dividerView = UIView()
        dividerView.backgroundColor = .separator
        dividerView.translatesAutoresizingMaskIntoConstraints = false

        phoneTextField.placeholder = "请输入 11 位手机号"
        phoneTextField.font = .systemFont(ofSize: 16)
        phoneTextField.textColor = .label
        phoneTextField.keyboardType = .numberPad
        phoneTextField.clearButtonMode = .whileEditing
        phoneTextField.delegate = self
        phoneTextField.translatesAutoresizingMaskIntoConstraints = false

        if !AuthSessionManager.shared.phoneNumber.isEmpty {
            phoneTextField.text = AuthSessionManager.shared.phoneNumber
        }

        phoneInputContainer.addSubview(prefixLabel)
        phoneInputContainer.addSubview(dividerView)
        phoneInputContainer.addSubview(phoneTextField)

        loginButton.setTitle("登录", for: .normal)
        loginButton.setTitleColor(.white, for: .normal)
        loginButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        loginButton.backgroundColor = AppTheme.primaryColor
        loginButton.layer.cornerRadius = 12
        loginButton.clipsToBounds = true
        loginButton.translatesAutoresizingMaskIntoConstraints = false
        loginButton.addTarget(
            self,
            action: #selector(loginButtonTapped),
            for: .touchUpInside
        )

        phoneCardView.addSubview(fieldTitleLabel)
        phoneCardView.addSubview(phoneInputContainer)
        phoneCardView.addSubview(loginButton)

        view.addSubview(phoneCardView)

        NSLayoutConstraint.activate([
            phoneCardView.topAnchor.constraint(
                equalTo: sloganLabel.bottomAnchor,
                constant: 40
            ),
            phoneCardView.leadingAnchor.constraint(
                equalTo: view.leadingAnchor,
                constant: 24
            ),
            phoneCardView.trailingAnchor.constraint(
                equalTo: view.trailingAnchor,
                constant: -24
            ),

            fieldTitleLabel.topAnchor.constraint(
                equalTo: phoneCardView.topAnchor,
                constant: 22
            ),
            fieldTitleLabel.leadingAnchor.constraint(
                equalTo: phoneCardView.leadingAnchor,
                constant: 20
            ),

            phoneInputContainer.topAnchor.constraint(
                equalTo: fieldTitleLabel.bottomAnchor,
                constant: 10
            ),
            phoneInputContainer.leadingAnchor.constraint(
                equalTo: phoneCardView.leadingAnchor,
                constant: 20
            ),
            phoneInputContainer.trailingAnchor.constraint(
                equalTo: phoneCardView.trailingAnchor,
                constant: -20
            ),
            phoneInputContainer.heightAnchor.constraint(equalToConstant: 50),

            prefixLabel.leadingAnchor.constraint(
                equalTo: phoneInputContainer.leadingAnchor,
                constant: 14
            ),
            prefixLabel.centerYAnchor.constraint(
                equalTo: phoneInputContainer.centerYAnchor
            ),

            dividerView.leadingAnchor.constraint(
                equalTo: prefixLabel.trailingAnchor,
                constant: 10
            ),
            dividerView.centerYAnchor.constraint(
                equalTo: phoneInputContainer.centerYAnchor
            ),
            dividerView.widthAnchor.constraint(equalToConstant: 0.5),
            dividerView.heightAnchor.constraint(equalToConstant: 18),

            phoneTextField.leadingAnchor.constraint(
                equalTo: dividerView.trailingAnchor,
                constant: 10
            ),
            phoneTextField.trailingAnchor.constraint(
                equalTo: phoneInputContainer.trailingAnchor,
                constant: -10
            ),
            phoneTextField.topAnchor.constraint(equalTo: phoneInputContainer.topAnchor),
            phoneTextField.bottomAnchor.constraint(equalTo: phoneInputContainer.bottomAnchor),

            loginButton.topAnchor.constraint(
                equalTo: phoneInputContainer.bottomAnchor,
                constant: 22
            ),
            loginButton.leadingAnchor.constraint(
                equalTo: phoneCardView.leadingAnchor,
                constant: 20
            ),
            loginButton.trailingAnchor.constraint(
                equalTo: phoneCardView.trailingAnchor,
                constant: -20
            ),
            loginButton.heightAnchor.constraint(equalToConstant: 50),
            loginButton.bottomAnchor.constraint(
                equalTo: phoneCardView.bottomAnchor,
                constant: -24
            ),
        ])
    }

    // MARK: - 生物识别验证卡片

    private func setupBiometricCard() {
        let biometricType = AuthSessionManager.shared.availableBiometricType()

        biometricCardView.layer.cornerRadius = 24
        biometricCardView.layer.borderWidth = 1
        biometricCardView.layer.shadowColor = UIColor.black.cgColor
        biometricCardView.layer.shadowOpacity = 0.08
        biometricCardView.layer.shadowRadius = 20
        biometricCardView.layer.shadowOffset = CGSize(width: 0, height: 8)
        biometricCardView.translatesAutoresizingMaskIntoConstraints = false

        biometricIconContainer.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.12)
        biometricIconContainer.layer.cornerRadius = 18
        biometricIconContainer.translatesAutoresizingMaskIntoConstraints = false

        biometricIconImageView.image = UIImage(
            systemName: biometricType.systemImageName,
            withConfiguration: UIImage.SymbolConfiguration(
                pointSize: 32,
                weight: .regular
            )
        )
        biometricIconImageView.tintColor = AppTheme.primaryColor
        biometricIconImageView.contentMode = .scaleAspectFit
        biometricIconImageView.translatesAutoresizingMaskIntoConstraints = false
        biometricIconContainer.addSubview(biometricIconImageView)

        biometricTitleLabel.text = "正在进行 \(biometricType.displayName) 验证"
        biometricTitleLabel.font = .systemFont(ofSize: 16, weight: .semibold)
        biometricTitleLabel.textColor = .label
        biometricTitleLabel.textAlignment = .center
        biometricTitleLabel.translatesAutoresizingMaskIntoConstraints = false

        let maskedPhone = AuthSessionManager.shared.maskedPhoneNumber
        biometricSubtitleLabel.text = maskedPhone.isEmpty
            ? "验证通过后直接进入\(AppConfig.appName)"
            : "\(maskedPhone) · 验证通过后直接进入"
        biometricSubtitleLabel.font = .systemFont(ofSize: 13)
        biometricSubtitleLabel.textColor = .secondaryLabel
        biometricSubtitleLabel.textAlignment = .center
        biometricSubtitleLabel.translatesAutoresizingMaskIntoConstraints = false

        biometricCardView.addSubview(biometricIconContainer)
        biometricCardView.addSubview(biometricTitleLabel)
        biometricCardView.addSubview(biometricSubtitleLabel)

        switchToPhoneButton.setTitle("使用手机号登录", for: .normal)
        switchToPhoneButton.setTitleColor(.secondaryLabel, for: .normal)
        switchToPhoneButton.titleLabel?.font = .systemFont(ofSize: 14, weight: .medium)
        switchToPhoneButton.translatesAutoresizingMaskIntoConstraints = false
        switchToPhoneButton.addTarget(
            self,
            action: #selector(switchToPhoneLoginTapped),
            for: .touchUpInside
        )

        view.addSubview(biometricCardView)
        view.addSubview(switchToPhoneButton)

        NSLayoutConstraint.activate([
            biometricCardView.topAnchor.constraint(
                equalTo: sloganLabel.bottomAnchor,
                constant: 44
            ),
            biometricCardView.leadingAnchor.constraint(
                equalTo: view.leadingAnchor,
                constant: 24
            ),
            biometricCardView.trailingAnchor.constraint(
                equalTo: view.trailingAnchor,
                constant: -24
            ),

            biometricIconContainer.topAnchor.constraint(
                equalTo: biometricCardView.topAnchor,
                constant: 32
            ),
            biometricIconContainer.centerXAnchor.constraint(
                equalTo: biometricCardView.centerXAnchor
            ),
            biometricIconContainer.widthAnchor.constraint(equalToConstant: 68),
            biometricIconContainer.heightAnchor.constraint(equalToConstant: 68),

            biometricIconImageView.centerXAnchor.constraint(
                equalTo: biometricIconContainer.centerXAnchor
            ),
            biometricIconImageView.centerYAnchor.constraint(
                equalTo: biometricIconContainer.centerYAnchor
            ),

            biometricTitleLabel.topAnchor.constraint(
                equalTo: biometricIconContainer.bottomAnchor,
                constant: 18
            ),
            biometricTitleLabel.leadingAnchor.constraint(
                equalTo: biometricCardView.leadingAnchor,
                constant: 20
            ),
            biometricTitleLabel.trailingAnchor.constraint(
                equalTo: biometricCardView.trailingAnchor,
                constant: -20
            ),

            biometricSubtitleLabel.topAnchor.constraint(
                equalTo: biometricTitleLabel.bottomAnchor,
                constant: 8
            ),
            biometricSubtitleLabel.leadingAnchor.constraint(
                equalTo: biometricCardView.leadingAnchor,
                constant: 20
            ),
            biometricSubtitleLabel.trailingAnchor.constraint(
                equalTo: biometricCardView.trailingAnchor,
                constant: -20
            ),
            biometricSubtitleLabel.bottomAnchor.constraint(
                equalTo: biometricCardView.bottomAnchor,
                constant: -32
            ),

            switchToPhoneButton.topAnchor.constraint(
                equalTo: biometricCardView.bottomAnchor,
                constant: 24
            ),
            switchToPhoneButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            switchToPhoneButton.heightAnchor.constraint(equalToConstant: 40),
        ])
    }

    private func setupFooter() {
        footerLabel.text = "仅在本地保存登录状态与隐私数据"
        footerLabel.font = .systemFont(ofSize: 12)
        footerLabel.textColor = .tertiaryLabel
        footerLabel.textAlignment = .center
        footerLabel.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(footerLabel)

        NSLayoutConstraint.activate([
            footerLabel.bottomAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.bottomAnchor,
                constant: -18
            ),
            footerLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
        ])
    }

    private func setupGestures() {
        let tapGesture = UITapGestureRecognizer(
            target: self,
            action: #selector(dismissKeyboard)
        )
        tapGesture.cancelsTouchesInView = false
        view.addGestureRecognizer(tapGesture)
    }

    // MARK: - 外观适配

    private func applyThemeColors() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        let glassOn = AppGlassTheme.isEnabled
        meshBackdropView.refreshAppearance()
        backgroundGradientLayer.isHidden = glassOn
        topGlowView.isHidden = glassOn
        bottomGlowView.isHidden = glassOn
        if glassOn {
            view.backgroundColor = AppGlassTheme.pageBackgroundColor
        }

        if isDark {
            backgroundGradientLayer.colors = [
                UIColor(red: 20 / 255.0, green: 19 / 255.0, blue: 29 / 255.0, alpha: 1).cgColor,
                UIColor(red: 27 / 255.0, green: 25 / 255.0, blue: 40 / 255.0, alpha: 1).cgColor,
                UIColor(red: 15 / 255.0, green: 16 / 255.0, blue: 22 / 255.0, alpha: 1).cgColor,
            ]
            topGlowView.backgroundColor =
                UIColor(red: 110 / 255.0, green: 97 / 255.0, blue: 148 / 255.0, alpha: 0.22)
            bottomGlowView.backgroundColor =
                UIColor(red: 59 / 255.0, green: 91 / 255.0, blue: 255 / 255.0, alpha: 0.16)

            let cardBg = UIColor(red: 28 / 255.0, green: 28 / 255.0, blue: 36 / 255.0, alpha: 0.88)
            let cardBorder = UIColor.white.withAlphaComponent(0.10)
            phoneCardView.zx_configureGlassSurface(
                cornerRadius: 24,
                level: .elevated,
                solidBackground: cardBg,
                solidBorderColor: cardBorder,
                solidBorderWidth: 1,
                showsShadow: true
            )
            biometricCardView.zx_configureGlassSurface(
                cornerRadius: 24,
                level: .elevated,
                solidBackground: cardBg,
                solidBorderColor: cardBorder,
                solidBorderWidth: 1,
                showsShadow: true
            )

            phoneInputContainer.backgroundColor = UIColor.white.withAlphaComponent(glassOn ? 0.09 : 0.06)
            phoneInputContainer.layer.borderColor = UIColor.white.withAlphaComponent(glassOn ? 0.18 : 0.12).cgColor
        } else {
            backgroundGradientLayer.colors = [
                UIColor(red: 245 / 255.0, green: 242 / 255.0, blue: 251 / 255.0, alpha: 1).cgColor,
                UIColor(red: 234 / 255.0, green: 239 / 255.0, blue: 250 / 255.0, alpha: 1).cgColor,
                UIColor(red: 248 / 255.0, green: 249 / 255.0, blue: 253 / 255.0, alpha: 1).cgColor,
            ]
            topGlowView.backgroundColor =
                UIColor(red: 196 / 255.0, green: 181 / 255.0, blue: 253 / 255.0, alpha: 0.35)
            bottomGlowView.backgroundColor =
                UIColor(red: 147 / 255.0, green: 197 / 255.0, blue: 253 / 255.0, alpha: 0.30)

            let cardBg = UIColor.white.withAlphaComponent(0.90)
            let cardBorder = UIColor.white
            phoneCardView.zx_configureGlassSurface(
                cornerRadius: 24,
                level: .elevated,
                solidBackground: cardBg,
                solidBorderColor: cardBorder,
                solidBorderWidth: 1,
                showsShadow: true
            )
            biometricCardView.zx_configureGlassSurface(
                cornerRadius: 24,
                level: .elevated,
                solidBackground: cardBg,
                solidBorderColor: cardBorder,
                solidBorderWidth: 1,
                showsShadow: true
            )

            phoneInputContainer.backgroundColor = glassOn
                ? UIColor.white.withAlphaComponent(0.45)
                : UIColor(red: 243 / 255.0, green: 244 / 255.0, blue: 248 / 255.0, alpha: 1)
            phoneInputContainer.layer.borderColor = (glassOn
                ? UIColor.white.withAlphaComponent(0.65)
                : UIColor.black.withAlphaComponent(0.05)).cgColor
        }
    }

    // MARK: - 模式切换

    private func applyMode(animated: Bool) {
        let isPhoneMode = mode == .phoneLogin

        let updates = {
            self.phoneCardView.isHidden = !isPhoneMode
            self.phoneCardView.alpha = isPhoneMode ? 1 : 0

            self.biometricCardView.isHidden = isPhoneMode
            self.biometricCardView.alpha = isPhoneMode ? 0 : 1

            self.switchToPhoneButton.isHidden = isPhoneMode
            self.switchToPhoneButton.alpha = isPhoneMode ? 0 : 1
        }

        if animated {
            if isPhoneMode {
                phoneCardView.isHidden = false
                phoneCardView.alpha = 0
            } else {
                biometricCardView.isHidden = false
                biometricCardView.alpha = 0
                switchToPhoneButton.isHidden = false
                switchToPhoneButton.alpha = 0
            }

            UIView.animate(withDuration: 0.25, animations: updates)
        } else {
            updates()
        }
    }

    // MARK: - 事件处理

    @objc private func dismissKeyboard() {
        view.endEditing(true)
    }

    @objc private func switchToPhoneLoginTapped() {
        mode = .phoneLogin
        applyMode(animated: true)
    }

    @objc private func loginButtonTapped() {
        view.endEditing(true)

        let phone = phoneTextField.text?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        guard !phone.isEmpty else {
            showTipAlert(message: "请输入手机号")
            return
        }

        guard AuthSessionManager.isValidPhoneNumber(phone) else {
            showTipAlert(message: "请输入有效的 11 位手机号")
            return
        }

        AuthSessionManager.shared.login(phoneNumber: phone)
        onLoginSuccess?(true)
    }

    private func startBiometricAuthentication() {
        let biometricType = AuthSessionManager.shared.availableBiometricType()
        let reason = "验证 \(biometricType.displayName) 以进入\(AppConfig.appName)"

        AuthSessionManager.shared.authenticateBiometric(reason: reason) { [weak self] success, _ in
            guard let self else { return }

            if success {
                self.onLoginSuccess?(false)
            } else {
                // 生物识别不通过或用户取消：直接切换为手机号与登录按钮页面
                self.mode = .phoneLogin
                self.applyMode(animated: true)
            }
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

// MARK: - UITextFieldDelegate

extension LoginViewController: UITextFieldDelegate {
    func textField(
        _ textField: UITextField,
        shouldChangeCharactersIn range: NSRange,
        replacementString string: String
    ) -> Bool {
        guard textField === phoneTextField else {
            return true
        }

        if string.isEmpty {
            return true
        }

        let allowed = CharacterSet.decimalDigits
        guard string.unicodeScalars.allSatisfy({ allowed.contains($0) }) else {
            return false
        }

        let currentText = textField.text ?? ""
        guard let textRange = Range(range, in: currentText) else {
            return false
        }

        let updated = currentText.replacingCharacters(in: textRange, with: string)
        return updated.count <= 11
    }
}
