//
//  AuthSessionManager.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/11.
//

import Foundation
import LocalAuthentication
import UIKit

/// 支持的生物识别类型
enum AppBiometricType {
    case faceID
    case touchID
    case none

    var displayName: String {
        switch self {
        case .faceID:
            return "Face ID"
        case .touchID:
            return "指纹"
        case .none:
            return "生物识别"
        }
    }

    var systemImageName: String {
        switch self {
        case .faceID:
            return "faceid"
        case .touchID:
            return "touchid"
        case .none:
            return "lock.shield"
        }
    }
}

/// 登录态与生物识别会话管理器
/// 统一管理手机号登录状态、生物识别开关、不再提示标记与后台超时锁屏
final class AuthSessionManager {
    static let shared = AuthSessionManager()

    /// 退出登录通知
    static let didLogoutNotification = Notification.Name("AppUserDidLogout")

    /// 个人资料（头像或昵称）变更通知
    static let profileDidChangeNotification = Notification.Name("AppUserProfileDidChange")

    private let loggedInKey = "appUserLoggedIn"
    private let phoneNumberKey = "appUserPhoneNumber"
    private let nicknameKey = "appUserNickname"
    private let biometricEnabledKey = "appBiometricSecurityEnabled"
    private let dismissedBiometricPromptKey = "appHasDismissedBiometricPrompt"

    /// 后台停留超过 15 分钟需要重新进行生物识别验证
    private let backgroundTimeoutSeconds: TimeInterval = 15 * 60

    /// 记录最近一次进入后台的时间
    private var backgroundEnteredAt: Date?

    private init() {}

    // MARK: - 登录与生物识别状态

    /// 是否已登录
    var isLoggedIn: Bool {
        get { UserDefaults.standard.bool(forKey: loggedInKey) }
        set { UserDefaults.standard.set(newValue, forKey: loggedInKey) }
    }

    /// 已登录的手机号
    var phoneNumber: String {
        get { UserDefaults.standard.string(forKey: phoneNumberKey) ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: phoneNumberKey) }
    }

    /// 用户昵称（首次登录时随机生成并持久化）
    var nickname: String {
        get { UserDefaults.standard.string(forKey: nicknameKey) ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: nicknameKey) }
    }

    /// 展示用昵称（若本地尚未生成则立即随机生成并保存）
    var displayNickname: String {
        let current = nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        if !current.isEmpty {
            return current
        }

        let generated = Self.generateRandomNickname()
        nickname = generated
        return generated
    }

    /// 更新用户昵称并通知刷新
    func updateNickname(_ newNickname: String) {
        nickname = newNickname.trimmingCharacters(in: .whitespacesAndNewlines)

        NotificationCenter.default.post(
            name: Self.profileDidChangeNotification,
            object: self
        )
    }

    // MARK: - 本地头像存储

    private var avatarFileURL: URL? {
        FileManager.default.urls(
            for: .documentDirectory,
            in: .userDomainMask
        ).first?.appendingPathComponent("user_avatar.jpg")
    }

    /// 全 App 统一的默认头像（白底 + 薰衣草紫人形图标，确保在我的、个人资料和全屏预览中完全一致）
    static let defaultAvatarImage: UIImage = {
        let size = CGSize(width: 240, height: 240)
        let renderer = UIGraphicsImageRenderer(size: size)

        return renderer.image { _ in
            UIColor.white.setFill()
            UIBezierPath(rect: CGRect(origin: .zero, size: size)).fill()

            let iconColor = UIColor(
                red: 0.43,
                green: 0.38,
                blue: 0.58,
                alpha: 1
            )
            let config = UIImage.SymbolConfiguration(pointSize: 132, weight: .regular)
            if let symbol = UIImage(systemName: "person.fill", withConfiguration: config)?
                .withTintColor(iconColor, renderingMode: .alwaysOriginal)
            {
                let symbolSize = symbol.size
                let origin = CGPoint(
                    x: (size.width - symbolSize.width) / 2,
                    y: (size.height - symbolSize.height) / 2 + 8
                )
                symbol.draw(in: CGRect(origin: origin, size: symbolSize))
            }
        }
    }()

    /// 读取本地保存的用户头像
    var avatarImage: UIImage? {
        guard let url = avatarFileURL,
              let data = try? Data(contentsOf: url)
        else {
            return nil
        }

        return UIImage(data: data)
    }

    /// 保存用户自定义头像到本地沙盒并通知刷新
    @discardableResult
    func saveAvatar(_ image: UIImage) -> Bool {
        guard let url = avatarFileURL,
              let data = image.jpegData(compressionQuality: 0.85)
        else {
            return false
        }

        do {
            try data.write(to: url, options: .atomic)
            NotificationCenter.default.post(
                name: Self.profileDidChangeNotification,
                object: self
            )
            return true
        } catch {
            print("保存头像失败：\(error)")
            return false
        }
    }

    /// 脱敏手机号（例如 138****8000）
    var maskedPhoneNumber: String {
        let digits = phoneNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        guard digits.count == 11 else {
            return digits
        }

        return "\(digits.prefix(3))****\(digits.suffix(4))"
    }

    /// 是否已开启生物识别快速登录 / 隐私保护（与设置页共用同一个存储键）
    var isBiometricEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: biometricEnabledKey) }
        set { UserDefaults.standard.set(newValue, forKey: biometricEnabledKey) }
    }

    /// 用户是否已经取消过首次生物识别设置引导（取消后以后不再提示）
    var hasDismissedBiometricPrompt: Bool {
        get { UserDefaults.standard.bool(forKey: dismissedBiometricPromptKey) }
        set { UserDefaults.standard.set(newValue, forKey: dismissedBiometricPromptKey) }
    }

    /// 检测当前设备可用的生物识别类型
    func availableBiometricType() -> AppBiometricType {
        let context = LAContext()
        var error: NSError?

        guard context.canEvaluatePolicy(
            .deviceOwnerAuthenticationWithBiometrics,
            error: &error
        ) else {
            return .none
        }

        switch context.biometryType {
        case .faceID:
            return .faceID
        case .touchID:
            return .touchID
        default:
            return .none
        }
    }

    /// 登录后进入主界面时，是否应弹窗提示用户开启生物识别
    var shouldPromptBiometricSetup: Bool {
        availableBiometricType() != .none
            && !isBiometricEnabled
            && !hasDismissedBiometricPrompt
    }

    /// 冷启动 App 时，是否直接触发定时生物识别验证
    var shouldRequireBiometricOnLaunch: Bool {
        isLoggedIn
            && isBiometricEnabled
            && availableBiometricType() != .none
    }

    // MARK: - 登录 / 退出 / 后台计时

    /// 校验 11 位中国大陆手机号
    static func isValidPhoneNumber(_ value: String) -> Bool {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.range(
            of: #"^1[3-9]\d{9}$"#,
            options: .regularExpression
        ) != nil
    }

    /// 随机生成一个风格统一的默认昵称
    static func generateRandomNickname() -> String {
        let prefixes = [
            "晨曦", "清风", "星河", "云端", "微光",
            "知秋", "晴空", "远山", "初见", "流年",
        ]
        let suffixes = [
            "行者", "旅人", "书客", "漫步者", "拾光者",
            "探索家", "思考者", "逐梦人",
        ]

        let prefix = prefixes.randomElement() ?? "知行"
        let suffix = suffixes.randomElement() ?? "行者"
        return "\(prefix)\(suffix)"
    }

    /// 保存登录成功状态
    func login(phoneNumber: String) {
        let trimmed = phoneNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        let isDifferentAccount = !self.phoneNumber.isEmpty && self.phoneNumber != trimmed

        self.phoneNumber = trimmed
        if nickname.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isDifferentAccount {
            nickname = Self.generateRandomNickname()
        }

        isLoggedIn = true
        backgroundEnteredAt = nil
    }

    /// 退出登录并通知根窗口切换回登录页
    func logout() {
        isLoggedIn = false
        backgroundEnteredAt = nil

        NotificationCenter.default.post(
            name: Self.didLogoutNotification,
            object: self
        )
    }

    /// 记录 App 进入后台时间
    func markEnteredBackground() {
        guard isLoggedIn, isBiometricEnabled else {
            backgroundEnteredAt = nil
            return
        }

        backgroundEnteredAt = Date()
    }

    /// 判断从后台返回前台时是否已超过 15 分钟需要重新验证
    func shouldRequireBiometricAfterBackground() -> Bool {
        defer { backgroundEnteredAt = nil }

        guard isLoggedIn,
              isBiometricEnabled,
              availableBiometricType() != .none,
              let enteredAt = backgroundEnteredAt
        else {
            return false
        }

        return Date().timeIntervalSince(enteredAt) >= backgroundTimeoutSeconds
    }

    // MARK: - 生物识别验证

    /// 执行系统生物识别验证
    func authenticateBiometric(
        reason: String,
        completion: @escaping (Bool, LAError.Code?) -> Void
    ) {
        let context = LAContext()
        context.localizedFallbackTitle = ""

        var error: NSError?
        guard context.canEvaluatePolicy(
            .deviceOwnerAuthenticationWithBiometrics,
            error: &error
        ) else {
            DispatchQueue.main.async {
                completion(false, (error as? LAError)?.code)
            }
            return
        }

        context.evaluatePolicy(
            .deviceOwnerAuthenticationWithBiometrics,
            localizedReason: reason
        ) { success, authError in
            DispatchQueue.main.async {
                let code = (authError as? LAError)?.code
                completion(success, code)
            }
        }
    }
}
