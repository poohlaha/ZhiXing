//
//  FundWatchlistManageViewControllers.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/25.
//

import UIKit

extension Notification.Name {
    static let fundGroupsDidChange = Notification.Name("ZhiXing.FundGroupsDidChange")
}

// MARK: - 基金分组模型与持久化存储

struct FundCustomGroup: Codable, Equatable {
    let id: String
    var name: String
    var fundIds: [String]
}

enum FundSmartGroupKind: String, CaseIterable {
    case all
    case hold
    case equity
    case bond
    case index
    case global

    var title: String {
        switch self {
        case .all: return "全部"
        case .hold: return "持有"
        case .equity: return "偏股"
        case .bond: return "偏债"
        case .index: return "指数"
        case .global: return "全球"
        }
    }

    var settingsSubtitle: String {
        switch self {
        case .all: return ""
        case .hold: return "分组开启后，持有基金将自动同步至自选并加入该分组"
        case .index: return "全部分组中的指数基金将会自动同步至该分组"
        case .equity: return "全部分组中的股票型和偏股混合型等基金将会自动同步至该分组"
        case .bond: return "全部分组中的债券型和偏债混合型等基金将会自动同步至该分组"
        case .global: return "全部分组中的QDII基金将会自动同步至该分组"
        }
    }

    var canToggle: Bool { self != .all }
}

enum FundWatchGroupItem: Equatable {
    case smart(FundSmartGroupKind)
    case custom(FundCustomGroup)

    var id: String {
        switch self {
        case let .smart(k): return "smart_\(k.rawValue)"
        case let .custom(g): return g.id
        }
    }

    var title: String {
        switch self {
        case let .smart(k): return k.title
        case let .custom(g): return g.name
        }
    }

    var isDefaultSmart: Bool {
        if case .smart = self { return true }
        return false
    }

    var isAll: Bool {
        if case .smart(.all) = self { return true }
        return false
    }
}

final class FundGroupStore {
    static let shared = FundGroupStore()

    private let customGroupsKey = "zx.fund.customGroups.v1"
    private let smartEnabledKey = "zx.fund.smartEnabled.v1"
    private let groupOrderKey = "zx.fund.groupOrder.v1"
    private let fundOrderByGroupKey = "zx.fund.fundOrderByGroup.v1"

    private(set) var customGroups: [FundCustomGroup] = []
    private(set) var smartEnabled: [String: Bool] = [:]
    private(set) var groupOrder: [String] = []
    private(set) var fundOrderByGroup: [String: [String]] = [:]

    private init() {
        load()
    }

    private func load() {
        let ud = UserDefaults.standard
        if let data = ud.data(forKey: customGroupsKey),
           let decoded = try? JSONDecoder().decode([FundCustomGroup].self, from: data)
        {
            customGroups = decoded
        }
        if let dict = ud.dictionary(forKey: smartEnabledKey) as? [String: Bool] {
            smartEnabled = dict
        } else {
            smartEnabled = [
                FundSmartGroupKind.hold.rawValue: true,
                FundSmartGroupKind.index.rawValue: true,
                FundSmartGroupKind.equity.rawValue: true,
                FundSmartGroupKind.bond.rawValue: true,
                FundSmartGroupKind.global.rawValue: true,
            ]
        }
        if let arr = ud.stringArray(forKey: groupOrderKey) {
            groupOrder = arr
        }
        if let data = ud.data(forKey: fundOrderByGroupKey),
           let decoded = try? JSONDecoder().decode([String: [String]].self, from: data)
        {
            fundOrderByGroup = decoded
        }
    }

    private func save() {
        let ud = UserDefaults.standard
        if let data = try? JSONEncoder().encode(customGroups) {
            ud.set(data, forKey: customGroupsKey)
        }
        ud.set(smartEnabled, forKey: smartEnabledKey)
        ud.set(groupOrder, forKey: groupOrderKey)
        if let data = try? JSONEncoder().encode(fundOrderByGroup) {
            ud.set(data, forKey: fundOrderByGroupKey)
        }
        NotificationCenter.default.post(name: .fundGroupsDidChange, object: nil)
    }

    func isSmartEnabled(_ kind: FundSmartGroupKind) -> Bool {
        if kind == .all { return true }
        return smartEnabled[kind.rawValue] ?? true
    }

    func setSmartEnabled(_ kind: FundSmartGroupKind, enabled: Bool) {
        guard kind.canToggle else { return }
        smartEnabled[kind.rawValue] = enabled
        save()
    }

    func allGroupsOrdered(onlyEnabled: Bool = false) -> [FundWatchGroupItem] {
        var items: [FundWatchGroupItem] = []
        for kind in FundSmartGroupKind.allCases {
            if onlyEnabled, !isSmartEnabled(kind) { continue }
            items.append(.smart(kind))
        }
        for g in customGroups {
            items.append(.custom(g))
        }
        if !groupOrder.isEmpty {
            let orderMap = Dictionary(uniqueKeysWithValues: groupOrder.enumerated().map { ($0.element, $0.offset) })
            items.sort { a, b in
                if a.isAll { return true }
                if b.isAll { return false }
                let ia = orderMap[a.id] ?? Int.max
                let ib = orderMap[b.id] ?? Int.max
                return ia < ib
            }
        }
        return items
    }

    func pinGroupToTop(_ groupId: String) {
        guard groupId != "smart_all" else { return }
        var ids = allGroupsOrdered(onlyEnabled: false).map(\.id).filter { $0 != "smart_all" && $0 != groupId }
        ids.insert(groupId, at: 0)
        groupOrder = ["smart_all"] + ids
        save()
    }

    @discardableResult
    func createCustomGroup(name: String, initialFundIds: [String] = []) -> FundCustomGroup? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let g = FundCustomGroup(id: "custom_\(UUID().uuidString.prefix(8))", name: trimmed, fundIds: initialFundIds)
        customGroups.append(g)
        save()
        return g
    }

    func renameCustomGroup(id: String, newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let idx = customGroups.firstIndex(where: { $0.id == id }) else { return }
        customGroups[idx].name = trimmed
        save()
    }

    func deleteCustomGroup(id: String) {
        customGroups.removeAll { $0.id == id }
        groupOrder.removeAll { $0 == id }
        fundOrderByGroup.removeValue(forKey: id)
        save()
    }

    func addFunds(_ fundIds: [String], toGroupIds groupIds: [String]) {
        guard !fundIds.isEmpty, !groupIds.isEmpty else { return }
        var changed = false
        for gid in groupIds {
            if let idx = customGroups.firstIndex(where: { $0.id == gid }) {
                var set = Set(customGroups[idx].fundIds)
                for fid in fundIds where !set.contains(fid) {
                    customGroups[idx].fundIds.append(fid)
                    set.insert(fid)
                    changed = true
                }
            }
        }
        if changed { save() }
    }

    func removeFunds(_ fundIds: Set<String>, from group: FundWatchGroupItem) {
        switch group {
        case let .custom(g):
            if let idx = customGroups.firstIndex(where: { $0.id == g.id }) {
                customGroups[idx].fundIds.removeAll { fundIds.contains($0) }
                fundOrderByGroup[g.id]?.removeAll { fundIds.contains($0) }
                save()
            }
        case .smart:
            let all = MarketStore.shared.watchlist.filter { fundIds.contains($0.id) }
            for q in all {
                MarketStore.shared.removeWatch(id: q.id)
            }
            NotificationCenter.default.post(name: .fundGroupsDidChange, object: nil)
        }
    }

    func saveOrder(_ orderedFundIds: [String], forGroupId groupId: String) {
        fundOrderByGroup[groupId] = orderedFundIds
        save()
    }

    func funds(in group: FundWatchGroupItem) -> [MarketQuote] {
        let all = MarketStore.shared.watchlist.filter { $0.kind == .fund }
        let holdings = MarketStore.shared.holdings
        var matched: [MarketQuote]
        switch group {
        case let .smart(kind):
            matched = all.filter { q in
                switch kind {
                case .all:
                    return true
                case .hold:
                    return (holdings[q.id]?.shares ?? 0) > 0
                case .equity:
                    return q.name.contains("混合") || q.name.contains("股票") || q.name.contains("医疗") || q.name.contains("蓝筹") || q.name.contains("成长")
                case .bond:
                    return q.name.contains("债")
                case .index:
                    return q.name.contains("指数") || q.name.contains("ETF") || q.name.contains("联接") || q.name.contains("标普") || q.name.contains("纳斯达克") || q.name.contains("富时")
                case .global:
                    return q.name.uppercased().contains("QDII") || q.name.contains("美国") || q.name.contains("标普") || q.name.contains("纳斯达克") || q.name.contains("富时") || q.name.contains("全球") || q.name.contains("恒生") || q.name.contains("港股") || q.name.contains("日经")
                }
            }
        case let .custom(g):
            let latest = customGroups.first(where: { $0.id == g.id }) ?? g
            let idSet = Set(latest.fundIds)
            matched = all.filter { idSet.contains($0.id) }
        }
        if let saved = fundOrderByGroup[group.id], !saved.isEmpty {
            let map = Dictionary(uniqueKeysWithValues: saved.enumerated().map { ($0.element, $0.offset) })
            matched.sort { a, b in
                let ia = map[a.id] ?? Int.max
                let ib = map[b.id] ?? Int.max
                return ia < ib
            }
        }
        return matched
    }
}

// MARK: - 自定义确认框 & 输入框（对齐图11，不使用系统弹窗）

func presentCustomConfirmModal(
    on hostVC: UIViewController,
    title: String,
    cancelTitle: String = "取消",
    confirmTitle: String = "确认解除",
    onConfirm: @escaping () -> Void
) {
    let overlay = UIControl(frame: hostVC.view.bounds)
    overlay.backgroundColor = UIColor.black.withAlphaComponent(0.42)
    overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    overlay.alpha = 0

    let card = UIView()
    card.backgroundColor = MarketTheme.cardBackground
    card.layer.cornerRadius = 14
    card.clipsToBounds = true
    card.translatesAutoresizingMaskIntoConstraints = false

    let tLbl = UILabel()
    tLbl.text = title
    tLbl.font = .systemFont(ofSize: 16.5, weight: .medium)
    tLbl.textColor = .label
    tLbl.textAlignment = .center
    tLbl.numberOfLines = 0
    tLbl.translatesAutoresizingMaskIntoConstraints = false

    let hLine = UIView()
    hLine.backgroundColor = UIColor.separator.withAlphaComponent(0.18)
    hLine.translatesAutoresizingMaskIntoConstraints = false

    let vLine = UIView()
    vLine.backgroundColor = UIColor.separator.withAlphaComponent(0.18)
    vLine.translatesAutoresizingMaskIntoConstraints = false

    let dismissOverlay: () -> Void = { [weak overlay] in
        UIView.animate(withDuration: 0.16, animations: { overlay?.alpha = 0 }) { _ in
            overlay?.removeFromSuperview()
        }
    }

    let cancelBtn = UIButton(type: .system)
    cancelBtn.setTitle(cancelTitle, for: .normal)
    cancelBtn.setTitleColor(MarketTheme.primaryColor, for: .normal)
    cancelBtn.titleLabel?.font = .systemFont(ofSize: 15.5, weight: .regular)
    cancelBtn.translatesAutoresizingMaskIntoConstraints = false
    cancelBtn.addAction(UIAction { _ in dismissOverlay() }, for: .touchUpInside)

    let confirmBtn = UIButton(type: .system)
    confirmBtn.setTitle(confirmTitle, for: .normal)
    confirmBtn.setTitleColor(MarketTheme.primaryColor, for: .normal)
    confirmBtn.titleLabel?.font = .systemFont(ofSize: 15.5, weight: .semibold)
    confirmBtn.translatesAutoresizingMaskIntoConstraints = false
    confirmBtn.addAction(UIAction { _ in
        dismissOverlay()
        onConfirm()
    }, for: .touchUpInside)

    [tLbl, hLine, vLine, cancelBtn, confirmBtn].forEach { card.addSubview($0) }
    overlay.addSubview(card)
    overlay.addAction(UIAction { _ in dismissOverlay() }, for: .touchUpInside)
    hostVC.view.addSubview(overlay)

    NSLayoutConstraint.activate([
        card.centerXAnchor.constraint(equalTo: overlay.centerXAnchor),
        card.centerYAnchor.constraint(equalTo: overlay.centerYAnchor),
        card.widthAnchor.constraint(equalToConstant: 276),

        tLbl.topAnchor.constraint(equalTo: card.topAnchor, constant: 26),
        tLbl.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 20),
        tLbl.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -20),

        hLine.topAnchor.constraint(equalTo: tLbl.bottomAnchor, constant: 24),
        hLine.leadingAnchor.constraint(equalTo: card.leadingAnchor),
        hLine.trailingAnchor.constraint(equalTo: card.trailingAnchor),
        hLine.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),

        cancelBtn.topAnchor.constraint(equalTo: hLine.bottomAnchor),
        cancelBtn.leadingAnchor.constraint(equalTo: card.leadingAnchor),
        cancelBtn.trailingAnchor.constraint(equalTo: vLine.leadingAnchor),
        cancelBtn.heightAnchor.constraint(equalToConstant: 48),
        cancelBtn.bottomAnchor.constraint(equalTo: card.bottomAnchor),

        vLine.topAnchor.constraint(equalTo: hLine.bottomAnchor),
        vLine.bottomAnchor.constraint(equalTo: card.bottomAnchor),
        vLine.centerXAnchor.constraint(equalTo: card.centerXAnchor),
        vLine.widthAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),

        confirmBtn.topAnchor.constraint(equalTo: hLine.bottomAnchor),
        confirmBtn.leadingAnchor.constraint(equalTo: vLine.trailingAnchor),
        confirmBtn.trailingAnchor.constraint(equalTo: card.trailingAnchor),
        confirmBtn.heightAnchor.constraint(equalToConstant: 48),
        confirmBtn.bottomAnchor.constraint(equalTo: card.bottomAnchor),
    ])

    UIView.animate(withDuration: 0.18) { overlay.alpha = 1 }
}

func presentCustomInputModal(
    on hostVC: UIViewController,
    title: String,
    placeholder: String,
    initialText: String = "",
    onConfirm: @escaping (String) -> Void
) {
    let overlay = UIControl(frame: hostVC.view.bounds)
    overlay.backgroundColor = UIColor.black.withAlphaComponent(0.42)
    overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    overlay.alpha = 0

    let card = UIView()
    card.backgroundColor = MarketTheme.cardBackground
    card.layer.cornerRadius = 14
    card.clipsToBounds = true
    card.translatesAutoresizingMaskIntoConstraints = false

    let tLbl = UILabel()
    tLbl.text = title
    tLbl.font = .systemFont(ofSize: 16.5, weight: .semibold)
    tLbl.textColor = .label
    tLbl.textAlignment = .center
    tLbl.translatesAutoresizingMaskIntoConstraints = false

    let tfWrap = UIView()
    tfWrap.backgroundColor = MarketTheme.softFill
    tfWrap.layer.cornerRadius = 8
    tfWrap.translatesAutoresizingMaskIntoConstraints = false

    let tf = UITextField()
    tf.text = initialText
    tf.placeholder = placeholder
    tf.font = .systemFont(ofSize: 15)
    tf.clearButtonMode = .whileEditing
    tf.translatesAutoresizingMaskIntoConstraints = false
    tfWrap.addSubview(tf)

    let hLine = UIView()
    hLine.backgroundColor = UIColor.separator.withAlphaComponent(0.18)
    hLine.translatesAutoresizingMaskIntoConstraints = false

    let vLine = UIView()
    vLine.backgroundColor = UIColor.separator.withAlphaComponent(0.18)
    vLine.translatesAutoresizingMaskIntoConstraints = false

    let dismissOverlay: () -> Void = { [weak overlay] in
        tf.resignFirstResponder()
        UIView.animate(withDuration: 0.16, animations: { overlay?.alpha = 0 }) { _ in
            overlay?.removeFromSuperview()
        }
    }

    let cancelBtn = UIButton(type: .system)
    cancelBtn.setTitle("取消", for: .normal)
    cancelBtn.setTitleColor(.secondaryLabel, for: .normal)
    cancelBtn.titleLabel?.font = .systemFont(ofSize: 15.5, weight: .regular)
    cancelBtn.translatesAutoresizingMaskIntoConstraints = false
    cancelBtn.addAction(UIAction { _ in dismissOverlay() }, for: .touchUpInside)

    let confirmBtn = UIButton(type: .system)
    confirmBtn.setTitle("确定", for: .normal)
    confirmBtn.setTitleColor(MarketTheme.primaryColor, for: .normal)
    confirmBtn.titleLabel?.font = .systemFont(ofSize: 15.5, weight: .semibold)
    confirmBtn.translatesAutoresizingMaskIntoConstraints = false
    confirmBtn.addAction(UIAction { _ in
        let text = String((tf.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).prefix(10))
        dismissOverlay()
        if !text.isEmpty { onConfirm(text) }
    }, for: .touchUpInside)

    [tLbl, tfWrap, hLine, vLine, cancelBtn, confirmBtn].forEach { card.addSubview($0) }
    overlay.addSubview(card)
    overlay.addAction(UIAction { _ in dismissOverlay() }, for: .touchUpInside)
    hostVC.view.addSubview(overlay)

    NSLayoutConstraint.activate([
        card.centerXAnchor.constraint(equalTo: overlay.centerXAnchor),
        card.centerYAnchor.constraint(equalTo: overlay.centerYAnchor, constant: -40),
        card.widthAnchor.constraint(equalToConstant: 280),

        tLbl.topAnchor.constraint(equalTo: card.topAnchor, constant: 20),
        tLbl.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 18),
        tLbl.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -18),

        tfWrap.topAnchor.constraint(equalTo: tLbl.bottomAnchor, constant: 16),
        tfWrap.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 18),
        tfWrap.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -18),
        tfWrap.heightAnchor.constraint(equalToConstant: 40),

        tf.leadingAnchor.constraint(equalTo: tfWrap.leadingAnchor, constant: 12),
        tf.trailingAnchor.constraint(equalTo: tfWrap.trailingAnchor, constant: -8),
        tf.topAnchor.constraint(equalTo: tfWrap.topAnchor),
        tf.bottomAnchor.constraint(equalTo: tfWrap.bottomAnchor),

        hLine.topAnchor.constraint(equalTo: tfWrap.bottomAnchor, constant: 20),
        hLine.leadingAnchor.constraint(equalTo: card.leadingAnchor),
        hLine.trailingAnchor.constraint(equalTo: card.trailingAnchor),
        hLine.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),

        cancelBtn.topAnchor.constraint(equalTo: hLine.bottomAnchor),
        cancelBtn.leadingAnchor.constraint(equalTo: card.leadingAnchor),
        cancelBtn.trailingAnchor.constraint(equalTo: vLine.leadingAnchor),
        cancelBtn.heightAnchor.constraint(equalToConstant: 46),
        cancelBtn.bottomAnchor.constraint(equalTo: card.bottomAnchor),

        vLine.topAnchor.constraint(equalTo: hLine.bottomAnchor),
        vLine.bottomAnchor.constraint(equalTo: card.bottomAnchor),
        vLine.centerXAnchor.constraint(equalTo: card.centerXAnchor),
        vLine.widthAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),

        confirmBtn.topAnchor.constraint(equalTo: hLine.bottomAnchor),
        confirmBtn.leadingAnchor.constraint(equalTo: vLine.trailingAnchor),
        confirmBtn.trailingAnchor.constraint(equalTo: card.trailingAnchor),
        confirmBtn.heightAnchor.constraint(equalToConstant: 46),
        confirmBtn.bottomAnchor.constraint(equalTo: card.bottomAnchor),
    ])

    UIView.animate(withDuration: 0.18, animations: { overlay.alpha = 1 }) { _ in
        tf.becomeFirstResponder()
    }
}

func presentCreateFundGroupAlert(from presenter: UIViewController, onCreated: ((FundCustomGroup) -> Void)? = nil) {
    presentCustomInputModal(on: presenter, title: "新建分组", placeholder: "请输入分组名称（最多10字）") { name in
        guard let g = FundGroupStore.shared.createCustomGroup(name: name) else { return }
        onCreated?(g)
    }
}

// MARK: - 1. 自选管理底部弹窗（图2、图3、图10、图11）

final class FundWatchlistManageSheetViewController: UIViewController {
    var onChanged: (() -> Void)?

    private let dimView = UIControl()
    private let sheetView = UIView()
    private let listStack = UIStackView()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        setupUI()
        renderRows()
        NotificationCenter.default.addObserver(self, selector: #selector(handleGroupsUpdated), name: .fundGroupsDidChange, object: nil)
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func handleGroupsUpdated() {
        renderRows()
        onChanged?()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        UIView.animate(withDuration: 0.24, delay: 0, options: .curveEaseOut) {
            self.dimView.alpha = 1
            self.sheetView.transform = .identity
        }
    }

    private func closeSheet(completion: (() -> Void)? = nil) {
        UIView.animate(withDuration: 0.2, animations: {
            self.dimView.alpha = 0
            self.sheetView.transform = CGAffineTransform(translationX: 0, y: 420)
        }) { _ in
            self.dismiss(animated: false, completion: completion)
        }
    }

    /// 保持「自选管理」弹窗在底层不隐藏，弹出带导航栏的子页面
    private func presentChildPage(_ vc: UIViewController) {
        vc.navigationItem.leftBarButtonItem = UIBarButtonItem(
            image: UIImage(systemName: "chevron.left"),
            style: .plain,
            target: self,
            action: #selector(dismissPresentedChild)
        )
        let nav = CommonNavigationController(rootViewController: vc)
        nav.modalPresentationStyle = .fullScreen
        present(nav, animated: true)
    }

    @objc private func dismissPresentedChild() {
        presentedViewController?.dismiss(animated: true) { [weak self] in
            self?.renderRows()
            self?.onChanged?()
        }
    }

    private func setupUI() {
        dimView.backgroundColor = UIColor.black.withAlphaComponent(0.42)
        dimView.frame = view.bounds
        dimView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        dimView.alpha = 0
        dimView.addAction(UIAction { [weak self] _ in self?.closeSheet() }, for: .touchUpInside)
        view.addSubview(dimView)

        sheetView.backgroundColor = MarketTheme.cardBackground
        sheetView.layer.cornerRadius = 18
        sheetView.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        sheetView.clipsToBounds = true
        sheetView.translatesAutoresizingMaskIntoConstraints = false
        sheetView.transform = CGAffineTransform(translationX: 0, y: 420)
        view.addSubview(sheetView)

        let titleLbl = UILabel()
        titleLbl.text = "自选管理"
        titleLbl.font = .systemFont(ofSize: 17, weight: .semibold)
        titleLbl.textAlignment = .center
        titleLbl.translatesAutoresizingMaskIntoConstraints = false

        let closeBtn = UIButton(type: .system)
        closeBtn.setImage(UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .regular)), for: .normal)
        closeBtn.tintColor = .secondaryLabel
        closeBtn.translatesAutoresizingMaskIntoConstraints = false
        closeBtn.addAction(UIAction { [weak self] _ in self?.closeSheet() }, for: .touchUpInside)

        // 顶部 3 按钮：文字不加粗（图2）
        let editAllBtn = makeActionChip(icon: "list.bullet", title: "编辑全部基金") { [weak self] in
            self?.presentChildPage(FundGroupEditViewController(group: .smart(.all), isModalRoot: true))
        }
        let addGroupBtn = makeActionChip(icon: "plus", title: "新建分组") { [weak self] in
            guard let self else { return }
            presentCreateFundGroupAlert(from: self) { _ in
                self.renderRows()
                self.onChanged?()
            }
        }
        let settingsBtn = makeActionChip(icon: "gearshape", title: "设置") { [weak self] in
            self?.presentChildPage(FundWatchlistSettingsViewController(isModalRoot: true))
        }
        let actionsRow = UIStackView(arrangedSubviews: [editAllBtn, addGroupBtn, settingsBtn])
        actionsRow.axis = .horizontal
        actionsRow.distribution = .fillEqually
        actionsRow.spacing = 10
        actionsRow.translatesAutoresizingMaskIntoConstraints = false

        let colHeader = UIView()
        colHeader.translatesAutoresizingMaskIntoConstraints = false
        let h1 = UILabel(); h1.text = "分组名称"; h1.font = .systemFont(ofSize: 12.5); h1.textColor = .secondaryLabel
        let h2 = UILabel(); h2.text = "编辑组内基金"; h2.font = .systemFont(ofSize: 12.5); h2.textColor = .secondaryLabel; h2.textAlignment = .right
        let h3 = UILabel(); h3.text = "置顶"; h3.font = .systemFont(ofSize: 12.5); h3.textColor = .secondaryLabel; h3.textAlignment = .center
        [h1, h2, h3].forEach { $0.translatesAutoresizingMaskIntoConstraints = false; colHeader.addSubview($0) }
        NSLayoutConstraint.activate([
            h1.leadingAnchor.constraint(equalTo: colHeader.leadingAnchor, constant: 18),
            h1.centerYAnchor.constraint(equalTo: colHeader.centerYAnchor),
            h3.trailingAnchor.constraint(equalTo: colHeader.trailingAnchor, constant: -14),
            h3.widthAnchor.constraint(equalToConstant: 44),
            h3.centerYAnchor.constraint(equalTo: colHeader.centerYAnchor),
            h2.trailingAnchor.constraint(equalTo: h3.leadingAnchor, constant: -14),
            h2.centerYAnchor.constraint(equalTo: colHeader.centerYAnchor),
        ])

        let scroll = UIScrollView()
        scroll.showsVerticalScrollIndicator = false
        scroll.translatesAutoresizingMaskIntoConstraints = false
        listStack.axis = .vertical
        listStack.spacing = 0
        listStack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(listStack)

        let confirmBtn = UIButton(type: .system)
        confirmBtn.setTitle("确定", for: .normal)
        confirmBtn.setTitleColor(.white, for: .normal)
        confirmBtn.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        confirmBtn.backgroundColor = MarketTheme.primaryColor
        confirmBtn.layer.cornerRadius = 10
        confirmBtn.translatesAutoresizingMaskIntoConstraints = false
        confirmBtn.addAction(UIAction { [weak self] _ in
            self?.onChanged?()
            self?.closeSheet()
        }, for: .touchUpInside)

        [titleLbl, closeBtn, actionsRow, colHeader, scroll, confirmBtn].forEach { sheetView.addSubview($0) }

        NSLayoutConstraint.activate([
            sheetView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            sheetView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            sheetView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            sheetView.heightAnchor.constraint(equalTo: view.heightAnchor, multiplier: 0.62),

            titleLbl.topAnchor.constraint(equalTo: sheetView.topAnchor, constant: 16),
            titleLbl.centerXAnchor.constraint(equalTo: sheetView.centerXAnchor),
            closeBtn.centerYAnchor.constraint(equalTo: titleLbl.centerYAnchor),
            closeBtn.trailingAnchor.constraint(equalTo: sheetView.trailingAnchor, constant: -14),
            closeBtn.widthAnchor.constraint(equalToConstant: 32),
            closeBtn.heightAnchor.constraint(equalToConstant: 32),

            actionsRow.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 16),
            actionsRow.leadingAnchor.constraint(equalTo: sheetView.leadingAnchor, constant: 14),
            actionsRow.trailingAnchor.constraint(equalTo: sheetView.trailingAnchor, constant: -14),
            actionsRow.heightAnchor.constraint(equalToConstant: 38),

            colHeader.topAnchor.constraint(equalTo: actionsRow.bottomAnchor, constant: 12),
            colHeader.leadingAnchor.constraint(equalTo: sheetView.leadingAnchor),
            colHeader.trailingAnchor.constraint(equalTo: sheetView.trailingAnchor),
            colHeader.heightAnchor.constraint(equalToConstant: 30),

            scroll.topAnchor.constraint(equalTo: colHeader.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: sheetView.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: sheetView.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: confirmBtn.topAnchor, constant: -12),

            listStack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            listStack.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor),
            listStack.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor),
            listStack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),

            confirmBtn.leadingAnchor.constraint(equalTo: sheetView.leadingAnchor, constant: 16),
            confirmBtn.trailingAnchor.constraint(equalTo: sheetView.trailingAnchor, constant: -16),
            confirmBtn.heightAnchor.constraint(equalToConstant: 46),
            confirmBtn.bottomAnchor.constraint(equalTo: sheetView.safeAreaLayoutGuide.bottomAnchor, constant: -12),
        ])
    }

    private func makeActionChip(icon: String, title: String, action: @escaping () -> Void) -> UIButton {
        let btn = UIButton(type: .system)
        btn.setImage(UIImage(systemName: icon, withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .regular)), for: .normal)
        btn.setTitle(" \(title)", for: .normal)
        btn.setTitleColor(.label, for: .normal)
        btn.tintColor = .secondaryLabel
        btn.titleLabel?.font = .systemFont(ofSize: 13, weight: .regular)
        btn.backgroundColor = MarketTheme.softFill
        btn.layer.cornerRadius = 8
        btn.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return btn
    }

    private func renderRows() {
        listStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let groups = FundGroupStore.shared.allGroupsOrdered(onlyEnabled: false)
        for g in groups {
            let row = UIView()
            row.translatesAutoresizingMaskIntoConstraints = false
            row.heightAnchor.constraint(equalToConstant: 52).isActive = true

            let badgeWrap = UIStackView()
            badgeWrap.axis = .horizontal
            badgeWrap.alignment = .center
            badgeWrap.spacing = 8
            badgeWrap.translatesAutoresizingMaskIntoConstraints = false

            // 自定义分组前置红色减号删除按钮（图10、图11）
            if case let .custom(cg) = g {
                let delBtn = UIButton(type: .system)
                delBtn.setImage(UIImage(systemName: "minus.circle.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 18, weight: .regular)), for: .normal)
                delBtn.tintColor = .systemRed
                delBtn.translatesAutoresizingMaskIntoConstraints = false
                delBtn.widthAnchor.constraint(equalToConstant: 24).isActive = true
                delBtn.heightAnchor.constraint(equalToConstant: 24).isActive = true
                delBtn.addAction(UIAction { [weak self] _ in
                    guard let self else { return }
                    presentCustomConfirmModal(on: self, title: "解除\(cg.name)分组") {
                        FundGroupStore.shared.deleteCustomGroup(id: cg.id)
                    }
                }, for: .touchUpInside)
                badgeWrap.addArrangedSubview(delBtn)
            }

            let nameLbl = UILabel()
            nameLbl.text = g.title
            nameLbl.font = .systemFont(ofSize: 16, weight: .regular)
            nameLbl.textColor = .label
            badgeWrap.addArrangedSubview(nameLbl)

            if g.isDefaultSmart, !g.isAll {
                let tag = UILabel()
                tag.text = " 智能分组 "
                tag.font = .systemFont(ofSize: 10.5, weight: .medium)
                tag.textColor = MarketTheme.primaryColor
                tag.backgroundColor = MarketTheme.primaryColor.withAlphaComponent(0.10)
                tag.layer.cornerRadius = 4
                tag.clipsToBounds = true
                badgeWrap.addArrangedSubview(tag)
            }

            let count = FundGroupStore.shared.funds(in: g).count
            let countLbl = UILabel()
            countLbl.text = "\(count)"
            countLbl.font = .monospacedDigitSystemFont(ofSize: 15, weight: .regular)
            countLbl.textColor = .label

            let editBtn = UIButton(type: .system)
            editBtn.setImage(UIImage(systemName: "square.and.pencil", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .regular)), for: .normal)
            editBtn.tintColor = .tertiaryLabel
            editBtn.addAction(UIAction { [weak self] _ in
                self?.presentChildPage(FundGroupEditViewController(group: g, isModalRoot: true))
            }, for: .touchUpInside)

            let editWrap = UIStackView(arrangedSubviews: [countLbl, editBtn])
            editWrap.axis = .horizontal
            editWrap.alignment = .center
            editWrap.spacing = 6
            editWrap.translatesAutoresizingMaskIntoConstraints = false

            let pinBtn = UIButton(type: .system)
            pinBtn.setImage(UIImage(systemName: "arrow.up.to.line", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .regular)), for: .normal)
            pinBtn.tintColor = g.isAll ? .clear : .tertiaryLabel
            pinBtn.isEnabled = !g.isAll
            pinBtn.translatesAutoresizingMaskIntoConstraints = false
            pinBtn.addAction(UIAction { [weak self] _ in
                FundGroupStore.shared.pinGroupToTop(g.id)
                self?.renderRows()
                self?.onChanged?()
            }, for: .touchUpInside)

            let sep = UIView()
            sep.backgroundColor = UIColor.separator.withAlphaComponent(0.16)
            sep.translatesAutoresizingMaskIntoConstraints = false

            [badgeWrap, editWrap, pinBtn, sep].forEach { row.addSubview($0) }
            NSLayoutConstraint.activate([
                badgeWrap.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 18),
                badgeWrap.centerYAnchor.constraint(equalTo: row.centerYAnchor),

                pinBtn.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14),
                pinBtn.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                pinBtn.widthAnchor.constraint(equalToConstant: 44),
                pinBtn.heightAnchor.constraint(equalToConstant: 36),

                editWrap.trailingAnchor.constraint(equalTo: pinBtn.leadingAnchor, constant: -16),
                editWrap.centerYAnchor.constraint(equalTo: row.centerYAnchor),

                sep.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 18),
                sep.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -18),
                sep.bottomAnchor.constraint(equalTo: row.bottomAnchor),
                sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
            ])
            listStack.addArrangedSubview(row)
        }
    }
}

// MARK: - 2. 自选设置页面（图3）

final class FundWatchlistSettingsViewController: UIViewController {
    private let isModalRoot: Bool

    init(isModalRoot: Bool = false) {
        self.isModalRoot = isModalRoot
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = MarketTheme.pageBackground
        let backBtn = UIButton(type: .system)
        backBtn.setImage(UIImage(systemName: "chevron.left", withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .medium)), for: .normal)
        backBtn.tintColor = .label
        backBtn.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            if self.isModalRoot {
                self.dismiss(animated: true)
            } else {
                self.navigationController?.popViewController(animated: true)
            }
        }, for: .touchUpInside)
        setupCustomNavigationBar(title: "自选设置", showsBackButton: !isModalRoot)
        if isModalRoot {
            navigationItem.leftBarButtonItem = UIBarButtonItem(customView: backBtn)
        }

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
        ])

        let toggleKinds: [FundSmartGroupKind] = [.hold, .index, .equity, .bond, .global]
        for kind in toggleKinds {
            let card = UIView()
            card.backgroundColor = MarketTheme.cardBackground
            card.layer.cornerRadius = 12

            let titleLbl = UILabel()
            titleLbl.text = kind.title
            titleLbl.font = .systemFont(ofSize: 16, weight: .semibold)
            titleLbl.textColor = .label

            let subLbl = UILabel()
            subLbl.text = kind.settingsSubtitle
            subLbl.font = .systemFont(ofSize: 12.5)
            subLbl.textColor = .secondaryLabel
            subLbl.numberOfLines = 0

            let textStack = UIStackView(arrangedSubviews: [titleLbl, subLbl])
            textStack.axis = .vertical
            textStack.spacing = 4

            let sw = UISwitch()
            sw.onTintColor = MarketTheme.primaryColor
            sw.isOn = FundGroupStore.shared.isSmartEnabled(kind)
            sw.addAction(UIAction { [weak sw] _ in
                FundGroupStore.shared.setSmartEnabled(kind, enabled: sw?.isOn ?? true)
            }, for: .valueChanged)
            sw.setContentHuggingPriority(.required, for: .horizontal)

            let row = UIStackView(arrangedSubviews: [textStack, sw])
            row.axis = .horizontal
            row.alignment = .center
            row.spacing = 12
            row.translatesAutoresizingMaskIntoConstraints = false
            card.addSubview(row)

            NSLayoutConstraint.activate([
                row.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
                row.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),
                row.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
                row.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            ])
            stack.addArrangedSubview(card)
        }
    }
}

// MARK: - 3. 编辑基金 / 编辑全部基金页面（图4、图5、图6、图7、图12、图13、图14）

final class FundGroupEditViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private var group: FundWatchGroupItem
    private let isModalRoot: Bool
    private var items: [MarketQuote] = []
    private var selectedIds: Set<String> = []

    private let tableView = UITableView(frame: .zero, style: .plain)
    private let groupTitleLbl = UILabel()
    private let selectAllBtn = UIButton(type: .system)
    private let deleteBtn = UIButton(type: .system)
    private let addToBtn = UIButton(type: .system)

    init(group: FundWatchGroupItem, isModalRoot: Bool = false) {
        self.group = group
        self.isModalRoot = isModalRoot
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = MarketTheme.pageBackground

        let backBtn = UIButton(type: .system)
        backBtn.setImage(UIImage(systemName: "chevron.left", withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .medium)), for: .normal)
        backBtn.tintColor = .label
        backBtn.addAction(UIAction { [weak self] _ in
            self?.finishAndClose()
        }, for: .touchUpInside)

        let doneBtn = UIButton(type: .system)
        doneBtn.setTitle("完成", for: .normal)
        doneBtn.setTitleColor(MarketTheme.primaryColor, for: .normal)
        doneBtn.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        doneBtn.addAction(UIAction { [weak self] _ in
            self?.finishAndClose()
        }, for: .touchUpInside)
        setupCustomNavigationBar(
            title: "编辑基金",
            showsBackButton: !isModalRoot,
            rightCustomView: doneBtn
        )
        if isModalRoot {
            navigationItem.leftBarButtonItem = UIBarButtonItem(customView: backBtn)
        }

        items = FundGroupStore.shared.funds(in: group)
        setupUI()
        updateBottomBarState()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        items = FundGroupStore.shared.funds(in: group)
        tableView.reloadData()
        updateBottomBarState()
    }

    private func finishAndClose() {
        FundGroupStore.shared.saveOrder(items.map(\.id), forGroupId: group.id)
        if isModalRoot {
            dismiss(animated: true)
        } else {
            navigationController?.popViewController(animated: true)
        }
    }

    private func presentAddFundsActionSheet() {
        guard case let .custom(cg) = group else {
            navigationController?.pushViewController(MarketFundSearchViewController(), animated: true)
            return
        }
        let overlay = UIControl(frame: view.bounds)
        overlay.backgroundColor = UIColor.black.withAlphaComponent(0.42)
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        overlay.alpha = 0

        let sheet = UIView()
        sheet.backgroundColor = MarketTheme.cardBackground
        sheet.layer.cornerRadius = 16
        sheet.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        sheet.clipsToBounds = true
        sheet.translatesAutoresizingMaskIntoConstraints = false
        sheet.transform = CGAffineTransform(translationX: 0, y: 220)

        let closeOverlay: ((() -> Void)?) -> Void = { [weak overlay, weak sheet] after in
            UIView.animate(withDuration: 0.18, animations: {
                overlay?.alpha = 0
                sheet?.transform = CGAffineTransform(translationX: 0, y: 220)
            }) { _ in
                overlay?.removeFromSuperview()
                after?()
            }
        }
        overlay.addAction(UIAction { _ in closeOverlay(nil) }, for: .touchUpInside)

        let opt1 = makeSheetOption(title: "添加自选列表中的基金") { [weak self] in
            closeOverlay {
                let picker = FundPickFromWatchlistViewController(targetGroup: cg)
                self?.navigationController?.pushViewController(picker, animated: true)
            }
        }
        let div1 = UIView(); div1.backgroundColor = UIColor.separator.withAlphaComponent(0.22); div1.heightAnchor.constraint(equalToConstant: 0.5).isActive = true
        let opt2 = makeSheetOption(title: "添加新基金") { [weak self] in
            closeOverlay {
                self?.navigationController?.pushViewController(MarketFundSearchViewController(), animated: true)
            }
        }
        let gap = UIView(); gap.backgroundColor = MarketTheme.pageBackground; gap.heightAnchor.constraint(equalToConstant: 8).isActive = true
        let cancelOpt = makeSheetOption(title: "取消") { closeOverlay(nil) }

        let stack = UIStackView(arrangedSubviews: [opt1, div1, opt2, gap, cancelOpt])
        stack.axis = .vertical
        stack.translatesAutoresizingMaskIntoConstraints = false
        sheet.addSubview(stack)
        overlay.addSubview(sheet)
        view.addSubview(overlay)

        NSLayoutConstraint.activate([
            sheet.leadingAnchor.constraint(equalTo: overlay.leadingAnchor),
            sheet.trailingAnchor.constraint(equalTo: overlay.trailingAnchor),
            sheet.bottomAnchor.constraint(equalTo: overlay.bottomAnchor),
            stack.topAnchor.constraint(equalTo: sheet.topAnchor),
            stack.leadingAnchor.constraint(equalTo: sheet.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: sheet.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: sheet.safeAreaLayoutGuide.bottomAnchor),
        ])

        UIView.animate(withDuration: 0.22, delay: 0, options: .curveEaseOut) {
            overlay.alpha = 1
            sheet.transform = .identity
        }
    }

    private func makeSheetOption(title: String, action: @escaping () -> Void) -> UIButton {
        let btn = UIButton(type: .system)
        btn.setTitle(title, for: .normal)
        btn.setTitleColor(.label, for: .normal)
        btn.titleLabel?.font = .systemFont(ofSize: 16, weight: .regular)
        btn.backgroundColor = MarketTheme.cardBackground
        btn.heightAnchor.constraint(equalToConstant: 54).isActive = true
        btn.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return btn
    }

    private func setupUI() {
        let topRow = UIView()
        topRow.translatesAutoresizingMaskIntoConstraints = false
        groupTitleLbl.text = group.title
        groupTitleLbl.font = .systemFont(ofSize: 20, weight: .bold)
        groupTitleLbl.textColor = .label
        groupTitleLbl.translatesAutoresizingMaskIntoConstraints = false
        topRow.addSubview(groupTitleLbl)

        if group.isDefaultSmart {
            let hint = UILabel()
            hint.text = group.isAll ? "*该分组不支持改名与删除" : "*该分组不支持改名"
            hint.font = .systemFont(ofSize: 12)
            hint.textColor = .secondaryLabel
            hint.translatesAutoresizingMaskIntoConstraints = false
            topRow.addSubview(hint)
            NSLayoutConstraint.activate([
                hint.trailingAnchor.constraint(equalTo: topRow.trailingAnchor, constant: -16),
                hint.centerYAnchor.constraint(equalTo: groupTitleLbl.centerYAnchor),
            ])
        } else if case let .custom(cg) = group {
            // 自定义分组名称后面直接加修改铅笔图标（图14）
            let renameBtn = UIButton(type: .system)
            renameBtn.setImage(UIImage(systemName: "square.and.pencil", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .regular)), for: .normal)
            renameBtn.tintColor = .secondaryLabel
            renameBtn.translatesAutoresizingMaskIntoConstraints = false
            renameBtn.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                let currentName = self.group.title
                presentCustomInputModal(on: self, title: "修改分组名称", placeholder: "请输入分组名称（最多10字）", initialText: currentName) { name in
                    FundGroupStore.shared.renameCustomGroup(id: cg.id, newName: name)
                    var updated = cg
                    updated.name = name
                    self.group = .custom(updated)
                    self.groupTitleLbl.text = name
                }
            }, for: .touchUpInside)
            topRow.addSubview(renameBtn)
            NSLayoutConstraint.activate([
                renameBtn.leadingAnchor.constraint(equalTo: groupTitleLbl.trailingAnchor, constant: 6),
                renameBtn.centerYAnchor.constraint(equalTo: groupTitleLbl.centerYAnchor),
                renameBtn.widthAnchor.constraint(equalToConstant: 28),
                renameBtn.heightAnchor.constraint(equalToConstant: 28),
            ])
        }

        NSLayoutConstraint.activate([
            groupTitleLbl.leadingAnchor.constraint(equalTo: topRow.leadingAnchor, constant: 16),
            groupTitleLbl.topAnchor.constraint(equalTo: topRow.topAnchor, constant: 8),
            groupTitleLbl.bottomAnchor.constraint(equalTo: topRow.bottomAnchor, constant: -8),
        ])
        view.addSubview(topRow)

        var listTopAnchor = topRow.bottomAnchor
        if group.isAll || !group.isDefaultSmart {
            let addBtn = UIButton(type: .system)
            addBtn.setTitle("＋ 添加其他基金", for: .normal)
            addBtn.setTitleColor(.label, for: .normal)
            addBtn.titleLabel?.font = .systemFont(ofSize: 15, weight: .regular)
            addBtn.backgroundColor = MarketTheme.cardBackground
            addBtn.layer.cornerRadius = 10
            addBtn.translatesAutoresizingMaskIntoConstraints = false
            addBtn.addAction(UIAction { [weak self] _ in
                self?.presentAddFundsActionSheet()
            }, for: .touchUpInside)
            view.addSubview(addBtn)
            NSLayoutConstraint.activate([
                addBtn.topAnchor.constraint(equalTo: topRow.bottomAnchor, constant: 4),
                addBtn.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
                addBtn.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),
                addBtn.heightAnchor.constraint(equalToConstant: 44),
            ])
            listTopAnchor = addBtn.bottomAnchor
        }

        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 14
        card.clipsToBounds = true
        card.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(card)

        let colHeader = UIView()
        colHeader.translatesAutoresizingMaskIntoConstraints = false
        let chName = UILabel(); chName.text = "名称代码"; chName.font = .systemFont(ofSize: 12.5); chName.textColor = .secondaryLabel
        let chSort = UILabel(); chSort.text = "排序"; chSort.font = .systemFont(ofSize: 12.5); chSort.textColor = .secondaryLabel; chSort.textAlignment = .center
        let chPin = UILabel(); chPin.text = "置顶"; chPin.font = .systemFont(ofSize: 12.5); chPin.textColor = .secondaryLabel; chPin.textAlignment = .center
        let chBell = UILabel(); chBell.text = "提醒"; chBell.font = .systemFont(ofSize: 12.5); chBell.textColor = .secondaryLabel; chBell.textAlignment = .center
        [chName, chBell, chPin, chSort].forEach { $0.translatesAutoresizingMaskIntoConstraints = false; colHeader.addSubview($0) }
        NSLayoutConstraint.activate([
            chName.leadingAnchor.constraint(equalTo: colHeader.leadingAnchor, constant: 46),
            chName.centerYAnchor.constraint(equalTo: colHeader.centerYAnchor),
            chSort.trailingAnchor.constraint(equalTo: colHeader.trailingAnchor, constant: -10),
            chSort.widthAnchor.constraint(equalToConstant: 36),
            chSort.centerYAnchor.constraint(equalTo: colHeader.centerYAnchor),
            chPin.trailingAnchor.constraint(equalTo: chSort.leadingAnchor, constant: -8),
            chPin.widthAnchor.constraint(equalToConstant: 36),
            chPin.centerYAnchor.constraint(equalTo: colHeader.centerYAnchor),
            chBell.trailingAnchor.constraint(equalTo: chPin.leadingAnchor, constant: -8),
            chBell.widthAnchor.constraint(equalToConstant: 36),
            chBell.centerYAnchor.constraint(equalTo: colHeader.centerYAnchor),
        ])
        card.addSubview(colHeader)

        tableView.backgroundColor = .clear
        tableView.separatorInset = UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 16)
        tableView.dataSource = self
        tableView.delegate = self
        tableView.isEditing = true
        tableView.allowsSelectionDuringEditing = true
        tableView.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(tableView)

        // 底部工具栏：全选左 | 删除正中 | 添加到右（图6、图14）
        let bottomBar = UIView()
        bottomBar.backgroundColor = MarketTheme.cardBackground
        bottomBar.translatesAutoresizingMaskIntoConstraints = false
        let barTopLine = UIView()
        barTopLine.backgroundColor = UIColor.separator.withAlphaComponent(0.25)
        barTopLine.translatesAutoresizingMaskIntoConstraints = false
        bottomBar.addSubview(barTopLine)

        selectAllBtn.setImage(UIImage(systemName: "circle"), for: .normal)
        selectAllBtn.setTitle(" 全选", for: .normal)
        selectAllBtn.titleLabel?.font = .systemFont(ofSize: 15, weight: .regular)
        selectAllBtn.tintColor = .tertiaryLabel
        selectAllBtn.setTitleColor(.label, for: .normal)
        selectAllBtn.translatesAutoresizingMaskIntoConstraints = false
        selectAllBtn.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            if self.selectedIds.count == self.items.count, !self.items.isEmpty {
                self.selectedIds.removeAll()
            } else {
                self.selectedIds = Set(self.items.map(\.id))
            }
            self.tableView.reloadData()
            self.updateBottomBarState()
        }, for: .touchUpInside)

        deleteBtn.setTitle("删除", for: .normal)
        deleteBtn.titleLabel?.font = .systemFont(ofSize: 15, weight: .regular)
        deleteBtn.translatesAutoresizingMaskIntoConstraints = false
        deleteBtn.addAction(UIAction { [weak self] _ in
            guard let self, !self.selectedIds.isEmpty else { return }
            if case .custom = self.group {
                presentThreeOptionDeleteModal(on: self) { action in
                    switch action {
                    case .both:
                        FundGroupStore.shared.removeFunds(self.selectedIds, from: .smart(.all))
                        self.items.removeAll { self.selectedIds.contains($0.id) }
                        self.selectedIds.removeAll()
                        self.tableView.reloadData()
                        self.updateBottomBarState()
                    case .currentOnly:
                        FundGroupStore.shared.removeFunds(self.selectedIds, from: self.group)
                        self.items.removeAll { self.selectedIds.contains($0.id) }
                        self.selectedIds.removeAll()
                        self.tableView.reloadData()
                        self.updateBottomBarState()
                    case .cancel:
                        break
                    }
                }
            } else {
                FundGroupStore.shared.removeFunds(self.selectedIds, from: self.group)
                self.items.removeAll { self.selectedIds.contains($0.id) }
                self.selectedIds.removeAll()
                self.tableView.reloadData()
                self.updateBottomBarState()
            }
        }, for: .touchUpInside)

        addToBtn.setTitle("添加到", for: .normal)
        addToBtn.titleLabel?.font = .systemFont(ofSize: 15, weight: .regular)
        addToBtn.translatesAutoresizingMaskIntoConstraints = false
        addToBtn.addAction(UIAction { [weak self] _ in
            guard let self, !self.selectedIds.isEmpty else { return }
            let sheet = FundAddToGroupSheetViewController(fundIds: Array(self.selectedIds))
            sheet.modalPresentationStyle = .overFullScreen
            self.present(sheet, animated: false)
        }, for: .touchUpInside)

        [selectAllBtn, deleteBtn, addToBtn].forEach { bottomBar.addSubview($0) }
        view.addSubview(bottomBar)

        NSLayoutConstraint.activate([
            topRow.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 4),
            topRow.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            topRow.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            card.topAnchor.constraint(equalTo: listTopAnchor, constant: 10),
            card.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            card.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            card.bottomAnchor.constraint(equalTo: bottomBar.topAnchor, constant: -8),

            colHeader.topAnchor.constraint(equalTo: card.topAnchor),
            colHeader.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            colHeader.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            colHeader.heightAnchor.constraint(equalToConstant: 36),

            tableView.topAnchor.constraint(equalTo: colHeader.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: card.bottomAnchor),

            bottomBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bottomBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomBar.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            barTopLine.topAnchor.constraint(equalTo: bottomBar.topAnchor),
            barTopLine.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor),
            barTopLine.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor),
            barTopLine.heightAnchor.constraint(equalToConstant: 0.5),

            selectAllBtn.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor, constant: 18),
            selectAllBtn.topAnchor.constraint(equalTo: bottomBar.topAnchor, constant: 10),
            selectAllBtn.bottomAnchor.constraint(equalTo: bottomBar.safeAreaLayoutGuide.bottomAnchor, constant: -10),

            deleteBtn.centerXAnchor.constraint(equalTo: bottomBar.centerXAnchor),
            deleteBtn.centerYAnchor.constraint(equalTo: selectAllBtn.centerYAnchor),

            addToBtn.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor, constant: -24),
            addToBtn.centerYAnchor.constraint(equalTo: selectAllBtn.centerYAnchor),
        ])
    }

    private func updateBottomBarState() {
        let allSelected = !items.isEmpty && selectedIds.count == items.count
        selectAllBtn.setImage(UIImage(systemName: allSelected ? "checkmark.circle.fill" : "circle"), for: .normal)
        selectAllBtn.tintColor = allSelected ? MarketTheme.primaryColor : .tertiaryLabel

        let hasSel = !selectedIds.isEmpty
        deleteBtn.isEnabled = hasSel
        deleteBtn.setTitleColor(hasSel ? MarketTheme.primaryColor : .tertiaryLabel, for: .normal)
        addToBtn.isEnabled = hasSel
        addToBtn.setTitleColor(hasSel ? MarketTheme.primaryColor : .tertiaryLabel, for: .normal)
    }

    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int { items.count }

    func tableView(_: UITableView, heightForRowAt _: IndexPath) -> CGFloat { 64 }

    func tableView(_: UITableView, editingStyleForRowAt _: IndexPath) -> UITableViewCell.EditingStyle { .none }

    func tableView(_: UITableView, shouldIndentWhileEditingRowAt _: IndexPath) -> Bool { false }

    func tableView(_: UITableView, canMoveRowAt _: IndexPath) -> Bool { true }

    func tableView(_: UITableView, moveRowAt sourceIndexPath: IndexPath, to destinationIndexPath: IndexPath) {
        let moved = items.remove(at: sourceIndexPath.row)
        items.insert(moved, at: destinationIndexPath.row)
        FundGroupStore.shared.saveOrder(items.map(\.id), forGroupId: group.id)
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let q = items[indexPath.row]
        let cell = tableView.dequeueReusableCell(withIdentifier: "FundEditCell") ?? UITableViewCell(style: .default, reuseIdentifier: "FundEditCell")
        cell.selectionStyle = .none
        cell.contentView.subviews.forEach { $0.removeFromSuperview() }

        let selected = selectedIds.contains(q.id)
        let checkIV = UIImageView(image: UIImage(systemName: selected ? "checkmark.circle.fill" : "circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 22, weight: .regular)))
        checkIV.contentMode = .scaleAspectFit
        checkIV.tintColor = selected ? MarketTheme.primaryColor : .tertiaryLabel

        let nameLbl = UILabel()
        nameLbl.text = q.name
        nameLbl.font = .systemFont(ofSize: 14.5, weight: .regular)
        nameLbl.textColor = .label
        nameLbl.numberOfLines = 2

        let codeLbl = UILabel()
        codeLbl.text = q.code
        codeLbl.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        codeLbl.textColor = .tertiaryLabel

        let textStack = UIStackView(arrangedSubviews: [nameLbl, codeLbl])
        textStack.axis = .vertical
        textStack.spacing = 2

        let bellBtn = UIButton(type: .system)
        bellBtn.setImage(UIImage(systemName: "bell", withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .regular)), for: .normal)
        bellBtn.tintColor = .tertiaryLabel
        bellBtn.addAction(UIAction { [weak self] _ in
            self?.navigationController?.pushViewController(FundSingleAlertViewController(fund: q), animated: true)
        }, for: .touchUpInside)

        let pinBtn = UIButton(type: .system)
        pinBtn.setImage(UIImage(systemName: "arrow.up.to.line", withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .regular)), for: .normal)
        pinBtn.tintColor = .tertiaryLabel
        pinBtn.addAction(UIAction { [weak self] _ in
            guard let self, let idx = self.items.firstIndex(where: { $0.id == q.id }) else { return }
            let m = self.items.remove(at: idx)
            self.items.insert(m, at: 0)
            FundGroupStore.shared.saveOrder(self.items.map(\.id), forGroupId: self.group.id)
            self.tableView.reloadData()
        }, for: .touchUpInside)

        [checkIV, textStack, bellBtn, pinBtn].forEach { $0.translatesAutoresizingMaskIntoConstraints = false; cell.contentView.addSubview($0) }
        NSLayoutConstraint.activate([
            checkIV.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor, constant: 14),
            checkIV.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor),
            checkIV.widthAnchor.constraint(equalToConstant: 24),
            checkIV.heightAnchor.constraint(equalToConstant: 24),

            pinBtn.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor, constant: -6),
            pinBtn.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor),
            pinBtn.widthAnchor.constraint(equalToConstant: 36),
            pinBtn.heightAnchor.constraint(equalToConstant: 36),

            bellBtn.trailingAnchor.constraint(equalTo: pinBtn.leadingAnchor, constant: -8),
            bellBtn.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor),
            bellBtn.widthAnchor.constraint(equalToConstant: 36),
            bellBtn.heightAnchor.constraint(equalToConstant: 36),

            textStack.leadingAnchor.constraint(equalTo: checkIV.trailingAnchor, constant: 10),
            textStack.trailingAnchor.constraint(equalTo: bellBtn.leadingAnchor, constant: -8),
            textStack.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor),
        ])
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let q = items[indexPath.row]
        if selectedIds.contains(q.id) {
            selectedIds.remove(q.id)
        } else {
            selectedIds.insert(q.id)
        }
        tableView.reloadRows(at: [indexPath], with: .none)
        updateBottomBarState()
    }
}

// MARK: - 4. 从自选列表中选择基金添加到分组（图13）

final class FundPickFromWatchlistViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let targetGroup: FundCustomGroup
    private var candidates: [MarketQuote] = []
    private var selectedIds: Set<String> = []
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let selectAllBtn = UIButton(type: .system)

    init(targetGroup: FundCustomGroup) {
        self.targetGroup = targetGroup
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = MarketTheme.pageBackground

        let confirmBtn = UIButton(type: .system)
        confirmBtn.setTitle("确定", for: .normal)
        confirmBtn.setTitleColor(MarketTheme.primaryColor, for: .normal)
        confirmBtn.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        confirmBtn.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            FundGroupStore.shared.addFunds(Array(self.selectedIds), toGroupIds: [self.targetGroup.id])
            self.navigationController?.popViewController(animated: true)
        }, for: .touchUpInside)
        setupCustomNavigationBar(title: "添加基金到\(targetGroup.name)", showsBackButton: true, rightCustomView: confirmBtn)

        let existing = Set(FundGroupStore.shared.customGroups.first(where: { $0.id == targetGroup.id })?.fundIds ?? targetGroup.fundIds)
        candidates = MarketStore.shared.watchlist.filter { $0.kind == .fund && !existing.contains($0.id) }

        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 14
        card.clipsToBounds = true
        card.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(card)

        let header = UILabel()
        header.text = "名称代码"
        header.font = .systemFont(ofSize: 12.5)
        header.textColor = .secondaryLabel
        header.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(header)

        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.delegate = self
        tableView.separatorInset = UIEdgeInsets(top: 0, left: 46, bottom: 0, right: 16)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(tableView)

        let bottomBar = UIView()
        bottomBar.backgroundColor = MarketTheme.cardBackground
        bottomBar.translatesAutoresizingMaskIntoConstraints = false
        let line = UIView()
        line.backgroundColor = UIColor.separator.withAlphaComponent(0.25)
        line.translatesAutoresizingMaskIntoConstraints = false
        bottomBar.addSubview(line)

        selectAllBtn.setImage(UIImage(systemName: "circle"), for: .normal)
        selectAllBtn.setTitle(" 全选", for: .normal)
        selectAllBtn.setTitleColor(.label, for: .normal)
        selectAllBtn.tintColor = .tertiaryLabel
        selectAllBtn.titleLabel?.font = .systemFont(ofSize: 15)
        selectAllBtn.translatesAutoresizingMaskIntoConstraints = false
        selectAllBtn.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            if self.selectedIds.count == self.candidates.count, !self.candidates.isEmpty {
                self.selectedIds.removeAll()
            } else {
                self.selectedIds = Set(self.candidates.map(\.id))
            }
            self.tableView.reloadData()
            self.updateSelectAll()
        }, for: .touchUpInside)
        bottomBar.addSubview(selectAllBtn)
        view.addSubview(bottomBar)

        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            card.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            card.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            card.bottomAnchor.constraint(equalTo: bottomBar.topAnchor, constant: -8),

            header.topAnchor.constraint(equalTo: card.topAnchor, constant: 12),
            header.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 46),

            tableView.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 8),
            tableView.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: card.bottomAnchor),

            bottomBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bottomBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomBar.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            line.topAnchor.constraint(equalTo: bottomBar.topAnchor),
            line.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor),
            line.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor),
            line.heightAnchor.constraint(equalToConstant: 0.5),

            selectAllBtn.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor, constant: 18),
            selectAllBtn.topAnchor.constraint(equalTo: bottomBar.topAnchor, constant: 10),
            selectAllBtn.bottomAnchor.constraint(equalTo: bottomBar.safeAreaLayoutGuide.bottomAnchor, constant: -10),
        ])
    }

    private func updateSelectAll() {
        let all = !candidates.isEmpty && selectedIds.count == candidates.count
        selectAllBtn.setImage(UIImage(systemName: all ? "checkmark.circle.fill" : "circle"), for: .normal)
        selectAllBtn.tintColor = all ? MarketTheme.primaryColor : .tertiaryLabel
    }

    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int { candidates.count }

    func tableView(_: UITableView, heightForRowAt _: IndexPath) -> CGFloat { 60 }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let q = candidates[indexPath.row]
        let cell = tableView.dequeueReusableCell(withIdentifier: "PickCell") ?? UITableViewCell(style: .default, reuseIdentifier: "PickCell")
        cell.selectionStyle = .none
        cell.contentView.subviews.forEach { $0.removeFromSuperview() }

        let selected = selectedIds.contains(q.id)
        let checkIV = UIImageView(image: UIImage(systemName: selected ? "checkmark.circle.fill" : "circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 22, weight: .regular)))
        checkIV.contentMode = .scaleAspectFit
        checkIV.tintColor = selected ? MarketTheme.primaryColor : .tertiaryLabel

        let nLbl = UILabel(); nLbl.text = q.name; nLbl.font = .systemFont(ofSize: 14.5); nLbl.numberOfLines = 2
        let cLbl = UILabel(); cLbl.text = q.code; cLbl.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular); cLbl.textColor = .tertiaryLabel
        let st = UIStackView(arrangedSubviews: [nLbl, cLbl]); st.axis = .vertical; st.spacing = 2

        [checkIV, st].forEach { $0.translatesAutoresizingMaskIntoConstraints = false; cell.contentView.addSubview($0) }
        NSLayoutConstraint.activate([
            checkIV.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor, constant: 14),
            checkIV.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor),
            checkIV.widthAnchor.constraint(equalToConstant: 24),
            checkIV.heightAnchor.constraint(equalToConstant: 24),

            st.leadingAnchor.constraint(equalTo: checkIV.trailingAnchor, constant: 10),
            st.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor, constant: -16),
            st.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor),
        ])
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let q = candidates[indexPath.row]
        if selectedIds.contains(q.id) { selectedIds.remove(q.id) } else { selectedIds.insert(q.id) }
        tableView.reloadRows(at: [indexPath], with: .none)
        updateSelectAll()
    }
}

// MARK: - 5. 基金添加到分组弹窗（图8、图9）

final class FundAddToGroupSheetViewController: UIViewController {
    private let fundIds: [String]
    private var selectedGroupIds: Set<String> = []
    private let dimView = UIControl()
    private let sheetView = UIView()
    private let listStack = UIStackView()

    init(fundIds: [String]) {
        self.fundIds = fundIds
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        // 预先选中已包含所选基金的自定义分组（图9）
        let idSet = Set(fundIds)
        for g in FundGroupStore.shared.customGroups {
            if !idSet.isEmpty, idSet.isSubset(of: Set(g.fundIds)) {
                selectedGroupIds.insert(g.id)
            }
        }
        setupUI()
        renderGroups()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        UIView.animate(withDuration: 0.22, delay: 0, options: .curveEaseOut) {
            self.dimView.alpha = 1
            self.sheetView.transform = .identity
        }
    }

    private func closeSheet() {
        UIView.animate(withDuration: 0.18, animations: {
            self.dimView.alpha = 0
            self.sheetView.transform = CGAffineTransform(translationX: 0, y: 320)
        }) { _ in
            self.dismiss(animated: false)
        }
    }

    private func setupUI() {
        dimView.backgroundColor = UIColor.black.withAlphaComponent(0.42)
        dimView.frame = view.bounds
        dimView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        dimView.alpha = 0
        dimView.addAction(UIAction { [weak self] _ in self?.closeSheet() }, for: .touchUpInside)
        view.addSubview(dimView)

        sheetView.backgroundColor = MarketTheme.cardBackground
        sheetView.layer.cornerRadius = 18
        sheetView.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        sheetView.translatesAutoresizingMaskIntoConstraints = false
        sheetView.transform = CGAffineTransform(translationX: 0, y: 320)
        view.addSubview(sheetView)

        let titleLbl = UILabel()
        titleLbl.text = "添加到分组"
        titleLbl.font = .systemFont(ofSize: 16.5, weight: .semibold)
        titleLbl.translatesAutoresizingMaskIntoConstraints = false

        let newBtn = UIButton(type: .system)
        newBtn.setTitle("＋ 新建分组", for: .normal)
        newBtn.setTitleColor(MarketTheme.primaryColor, for: .normal)
        newBtn.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .medium)
        newBtn.translatesAutoresizingMaskIntoConstraints = false
        newBtn.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            // 新建分组后不自动选中（图9）
            presentCreateFundGroupAlert(from: self) { _ in
                self.renderGroups()
            }
        }, for: .touchUpInside)

        listStack.axis = .vertical
        listStack.spacing = 0
        listStack.translatesAutoresizingMaskIntoConstraints = false

        let confirmBtn = UIButton(type: .system)
        confirmBtn.setTitle("确定", for: .normal)
        confirmBtn.setTitleColor(.white, for: .normal)
        confirmBtn.titleLabel?.font = .systemFont(ofSize: 15.5, weight: .semibold)
        confirmBtn.backgroundColor = MarketTheme.primaryColor
        confirmBtn.layer.cornerRadius = 10
        confirmBtn.translatesAutoresizingMaskIntoConstraints = false
        confirmBtn.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            for g in FundGroupStore.shared.customGroups {
                if self.selectedGroupIds.contains(g.id) {
                    FundGroupStore.shared.addFunds(self.fundIds, toGroupIds: [g.id])
                } else {
                    FundGroupStore.shared.removeFunds(Set(self.fundIds), from: .custom(g))
                }
            }
            self.closeSheet()
        }, for: .touchUpInside)

        [titleLbl, newBtn, listStack, confirmBtn].forEach { sheetView.addSubview($0) }
        NSLayoutConstraint.activate([
            sheetView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            sheetView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            sheetView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            titleLbl.topAnchor.constraint(equalTo: sheetView.topAnchor, constant: 18),
            titleLbl.leadingAnchor.constraint(equalTo: sheetView.leadingAnchor, constant: 18),
            newBtn.centerYAnchor.constraint(equalTo: titleLbl.centerYAnchor),
            newBtn.trailingAnchor.constraint(equalTo: sheetView.trailingAnchor, constant: -16),

            listStack.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 12),
            listStack.leadingAnchor.constraint(equalTo: sheetView.leadingAnchor),
            listStack.trailingAnchor.constraint(equalTo: sheetView.trailingAnchor),

            confirmBtn.topAnchor.constraint(equalTo: listStack.bottomAnchor, constant: 16),
            confirmBtn.leadingAnchor.constraint(equalTo: sheetView.leadingAnchor, constant: 16),
            confirmBtn.trailingAnchor.constraint(equalTo: sheetView.trailingAnchor, constant: -16),
            confirmBtn.heightAnchor.constraint(equalToConstant: 44),
            confirmBtn.bottomAnchor.constraint(equalTo: sheetView.safeAreaLayoutGuide.bottomAnchor, constant: -14),
        ])
    }

    private func renderGroups() {
        listStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let groups = FundGroupStore.shared.customGroups
        if groups.isEmpty {
            let empty = UILabel()
            empty.text = "暂无自定义分组"
            empty.font = .systemFont(ofSize: 13.5)
            empty.textColor = .secondaryLabel
            empty.textAlignment = .center
            empty.heightAnchor.constraint(equalToConstant: 72).isActive = true
            listStack.addArrangedSubview(empty)
            return
        }
        for g in groups {
            let row = UIControl()
            row.heightAnchor.constraint(equalToConstant: 48).isActive = true
            let selected = selectedGroupIds.contains(g.id)
            let icon = UIImageView(image: UIImage(systemName: selected ? "checkmark.circle.fill" : "circle"))
            icon.contentMode = .scaleAspectFit
            icon.tintColor = selected ? MarketTheme.primaryColor : .tertiaryLabel
            icon.translatesAutoresizingMaskIntoConstraints = false
            let lbl = UILabel()
            lbl.text = g.name
            lbl.font = .systemFont(ofSize: 15)
            lbl.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(icon)
            row.addSubview(lbl)
            NSLayoutConstraint.activate([
                icon.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 18),
                icon.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                icon.widthAnchor.constraint(equalToConstant: 22),
                icon.heightAnchor.constraint(equalToConstant: 22),
                lbl.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 12),
                lbl.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            ])
            row.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                if self.selectedGroupIds.contains(g.id) {
                    self.selectedGroupIds.remove(g.id)
                } else {
                    self.selectedGroupIds.insert(g.id)
                }
                self.renderGroups()
            }, for: .touchUpInside)
            listStack.addArrangedSubview(row)
        }
    }
}

// MARK: - 6. 自定义删除三选项弹窗（图8）

enum FundGroupDeleteOption {
    case both
    case currentOnly
    case cancel
}

func presentThreeOptionDeleteModal(on hostVC: UIViewController, onSelect: @escaping (FundGroupDeleteOption) -> Void) {
    let overlay = UIControl(frame: hostVC.view.bounds)
    overlay.backgroundColor = UIColor.black.withAlphaComponent(0.42)
    overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    overlay.alpha = 0

    let card = UIView()
    card.backgroundColor = MarketTheme.cardBackground
    card.layer.cornerRadius = 14
    card.clipsToBounds = true
    card.translatesAutoresizingMaskIntoConstraints = false

    let tLbl = UILabel()
    tLbl.text = "是否将基金同时从其他分组中一并删除？"
    tLbl.font = .systemFont(ofSize: 15.5, weight: .regular)
    tLbl.textColor = .label
    tLbl.textAlignment = .center
    tLbl.numberOfLines = 0
    tLbl.translatesAutoresizingMaskIntoConstraints = false

    let dismissOverlay: () -> Void = { [weak overlay] in
        UIView.animate(withDuration: 0.16, animations: { overlay?.alpha = 0 }) { _ in
            overlay?.removeFromSuperview()
        }
    }

    func makeDivider() -> UIView {
        let d = UIView()
        d.backgroundColor = UIColor.separator.withAlphaComponent(0.18)
        d.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale).isActive = true
        return d
    }

    func makeBtn(_ title: String, bold: Bool = false, action: FundGroupDeleteOption) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(title, for: .normal)
        b.setTitleColor(MarketTheme.primaryColor, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 16, weight: bold ? .semibold : .regular)
        b.heightAnchor.constraint(equalToConstant: 48).isActive = true
        b.addAction(UIAction { _ in
            dismissOverlay()
            onSelect(action)
        }, for: .touchUpInside)
        return b
    }

    let tWrap = UIView()
    tWrap.addSubview(tLbl)
    NSLayoutConstraint.activate([
        tLbl.topAnchor.constraint(equalTo: tWrap.topAnchor, constant: 22),
        tLbl.bottomAnchor.constraint(equalTo: tWrap.bottomAnchor, constant: -22),
        tLbl.leadingAnchor.constraint(equalTo: tWrap.leadingAnchor, constant: 20),
        tLbl.trailingAnchor.constraint(equalTo: tWrap.trailingAnchor, constant: -20),
    ])

    let stack = UIStackView(arrangedSubviews: [
        tWrap,
        makeDivider(),
        makeBtn("同时删除", bold: true, action: .both),
        makeDivider(),
        makeBtn("仅从本组删除", action: .currentOnly),
        makeDivider(),
        makeBtn("取消", action: .cancel),
    ])
    stack.axis = .vertical
    stack.translatesAutoresizingMaskIntoConstraints = false
    card.addSubview(stack)
    overlay.addSubview(card)
    overlay.addAction(UIAction { _ in dismissOverlay() }, for: .touchUpInside)
    hostVC.view.addSubview(overlay)

    NSLayoutConstraint.activate([
        card.centerXAnchor.constraint(equalTo: overlay.centerXAnchor),
        card.centerYAnchor.constraint(equalTo: overlay.centerYAnchor),
        card.widthAnchor.constraint(equalToConstant: 280),
        stack.topAnchor.constraint(equalTo: card.topAnchor),
        stack.bottomAnchor.constraint(equalTo: card.bottomAnchor),
        stack.leadingAnchor.constraint(equalTo: card.leadingAnchor),
        stack.trailingAnchor.constraint(equalTo: card.trailingAnchor),
    ])

    UIView.animate(withDuration: 0.18) { overlay.alpha = 1 }
}

// MARK: - 7. 提醒说明底部弹窗（图11、图12）

func presentFundAlertInfoSheet(
    on hostVC: UIViewController,
    title: String,
    subtitle: String,
    previewBanner: String
) {
    let overlay = UIControl(frame: hostVC.view.bounds)
    overlay.backgroundColor = UIColor.black.withAlphaComponent(0.42)
    overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    overlay.alpha = 0

    let sheet = UIView()
    sheet.backgroundColor = MarketTheme.cardBackground
    sheet.layer.cornerRadius = 18
    sheet.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
    sheet.translatesAutoresizingMaskIntoConstraints = false
    sheet.transform = CGAffineTransform(translationX: 0, y: 320)

    let closeSheet: () -> Void = { [weak overlay, weak sheet] in
        UIView.animate(withDuration: 0.18, animations: {
            overlay?.alpha = 0
            sheet?.transform = CGAffineTransform(translationX: 0, y: 320)
        }) { _ in
            overlay?.removeFromSuperview()
        }
    }
    overlay.addAction(UIAction { _ in closeSheet() }, for: .touchUpInside)

    let tLbl = UILabel()
    tLbl.text = title
    tLbl.font = .systemFont(ofSize: 18, weight: .semibold)
    tLbl.textAlignment = .center
    tLbl.translatesAutoresizingMaskIntoConstraints = false

    let xBtn = UIButton(type: .system)
    xBtn.setImage(UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .regular)), for: .normal)
    xBtn.tintColor = .tertiaryLabel
    xBtn.translatesAutoresizingMaskIntoConstraints = false
    xBtn.addAction(UIAction { _ in closeSheet() }, for: .touchUpInside)

    let subLbl = UILabel()
    subLbl.text = subtitle
    subLbl.font = .systemFont(ofSize: 14)
    subLbl.textColor = .secondaryLabel
    subLbl.textAlignment = .center
    subLbl.numberOfLines = 0
    subLbl.translatesAutoresizingMaskIntoConstraints = false

    // 预览示例卡
    let previewCard = UIView()
    previewCard.backgroundColor = MarketTheme.cardBackground
    previewCard.layer.cornerRadius = 12
    previewCard.layer.borderColor = UIColor.separator.withAlphaComponent(0.18).cgColor
    previewCard.layer.borderWidth = 1.0 / UIScreen.main.scale
    previewCard.translatesAutoresizingMaskIntoConstraints = false

    let banner = UIView()
    banner.backgroundColor = MarketTheme.primaryColor.withAlphaComponent(0.10)
    banner.layer.cornerRadius = 6
    banner.translatesAutoresizingMaskIntoConstraints = false
    let bannerLbl = UILabel()
    bannerLbl.text = "● \(previewBanner)"
    bannerLbl.font = .systemFont(ofSize: 12.5, weight: .medium)
    bannerLbl.textColor = MarketTheme.primaryColor
    bannerLbl.translatesAutoresizingMaskIntoConstraints = false
    banner.addSubview(bannerLbl)

    let sampleName = UILabel()
    sampleName.text = "示例指数基金A"
    sampleName.font = .systemFont(ofSize: 14.5, weight: .medium)
    let sampleVal = UILabel()
    sampleVal.text = "1.2345  +1.08%"
    sampleVal.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .regular)
    sampleVal.textColor = MarketTheme.changeColor(for: 1.08)
    let sampleRow = UIStackView(arrangedSubviews: [sampleName, UIView(), sampleVal])
    sampleRow.axis = .horizontal
    sampleRow.translatesAutoresizingMaskIntoConstraints = false

    previewCard.addSubview(sampleRow)
    previewCard.addSubview(banner)

    let okBtn = UIButton(type: .system)
    okBtn.setTitle("我知道了", for: .normal)
    okBtn.setTitleColor(.white, for: .normal)
    okBtn.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
    okBtn.backgroundColor = MarketTheme.primaryColor
    okBtn.layer.cornerRadius = 23
    okBtn.translatesAutoresizingMaskIntoConstraints = false
    okBtn.addAction(UIAction { _ in closeSheet() }, for: .touchUpInside)

    [tLbl, xBtn, subLbl, previewCard, okBtn].forEach { sheet.addSubview($0) }
    overlay.addSubview(sheet)
    hostVC.view.addSubview(overlay)

    NSLayoutConstraint.activate([
        sheet.leadingAnchor.constraint(equalTo: overlay.leadingAnchor),
        sheet.trailingAnchor.constraint(equalTo: overlay.trailingAnchor),
        sheet.bottomAnchor.constraint(equalTo: overlay.bottomAnchor),

        tLbl.topAnchor.constraint(equalTo: sheet.topAnchor, constant: 20),
        tLbl.centerXAnchor.constraint(equalTo: sheet.centerXAnchor),
        xBtn.centerYAnchor.constraint(equalTo: tLbl.centerYAnchor),
        xBtn.trailingAnchor.constraint(equalTo: sheet.trailingAnchor, constant: -16),

        subLbl.topAnchor.constraint(equalTo: tLbl.bottomAnchor, constant: 14),
        subLbl.leadingAnchor.constraint(equalTo: sheet.leadingAnchor, constant: 24),
        subLbl.trailingAnchor.constraint(equalTo: sheet.trailingAnchor, constant: -24),

        previewCard.topAnchor.constraint(equalTo: subLbl.bottomAnchor, constant: 18),
        previewCard.leadingAnchor.constraint(equalTo: sheet.leadingAnchor, constant: 22),
        previewCard.trailingAnchor.constraint(equalTo: sheet.trailingAnchor, constant: -22),

        sampleRow.topAnchor.constraint(equalTo: previewCard.topAnchor, constant: 14),
        sampleRow.leadingAnchor.constraint(equalTo: previewCard.leadingAnchor, constant: 14),
        sampleRow.trailingAnchor.constraint(equalTo: previewCard.trailingAnchor, constant: -14),

        banner.topAnchor.constraint(equalTo: sampleRow.bottomAnchor, constant: 12),
        banner.leadingAnchor.constraint(equalTo: previewCard.leadingAnchor, constant: 12),
        banner.trailingAnchor.constraint(equalTo: previewCard.trailingAnchor, constant: -12),
        banner.bottomAnchor.constraint(equalTo: previewCard.bottomAnchor, constant: -12),
        bannerLbl.topAnchor.constraint(equalTo: banner.topAnchor, constant: 8),
        bannerLbl.bottomAnchor.constraint(equalTo: banner.bottomAnchor, constant: -8),
        bannerLbl.leadingAnchor.constraint(equalTo: banner.leadingAnchor, constant: 10),
        bannerLbl.trailingAnchor.constraint(equalTo: banner.trailingAnchor, constant: -10),

        okBtn.topAnchor.constraint(equalTo: previewCard.bottomAnchor, constant: 22),
        okBtn.leadingAnchor.constraint(equalTo: sheet.leadingAnchor, constant: 20),
        okBtn.trailingAnchor.constraint(equalTo: sheet.trailingAnchor, constant: -20),
        okBtn.heightAnchor.constraint(equalToConstant: 46),
        okBtn.bottomAnchor.constraint(equalTo: sheet.safeAreaLayoutGuide.bottomAnchor, constant: -16),
    ])

    UIView.animate(withDuration: 0.22, delay: 0, options: .curveEaseOut) {
        overlay.alpha = 1
        sheet.transform = .identity
    }
}

// MARK: - 8. 单只基金变动提醒页面（图2、图10）

final class FundSingleAlertViewController: UIViewController {
    private let fund: MarketQuote
    private let upTF = UITextField()
    private let downTF = UITextField()
    private let upSwitch = UISwitch()
    private let downSwitch = UISwitch()
    private let limitSwitch = UISwitch()

    init(fund: MarketQuote) {
        self.fund = fund
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = MarketTheme.pageBackground
        setupCustomNavigationBar(title: "变动提醒", showsBackButton: true)
        setupUI()
    }

    private func setupUI() {
        let nameLbl = UILabel()
        nameLbl.text = fund.name
        nameLbl.font = .systemFont(ofSize: 16, weight: .semibold)

        let navLbl = UILabel()
        let pctStr = MarketTheme.formatPercent(fund.changePercent)
        let attr = NSMutableAttributedString(
            string: "最新净值：\(fund.price > 0 ? String(format: "%.4f", fund.price) : "--")  ",
            attributes: [.font: UIFont.systemFont(ofSize: 12.5), .foregroundColor: UIColor.secondaryLabel]
        )
        attr.append(NSAttributedString(
            string: pctStr,
            attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .medium), .foregroundColor: MarketTheme.changeColor(for: fund.changePercent)]
        ))
        navLbl.attributedText = attr

        let card1 = UIView()
        card1.backgroundColor = MarketTheme.cardBackground
        card1.layer.cornerRadius = 14

        let c1Title = UILabel(); c1Title.text = "自选基金涨跌提醒"; c1Title.font = .systemFont(ofSize: 16, weight: .semibold)
        let c1Info = UIButton(type: .system)
        c1Info.setImage(UIImage(systemName: "info.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .regular)), for: .normal)
        c1Info.tintColor = .tertiaryLabel
        c1Info.translatesAutoresizingMaskIntoConstraints = false
        c1Info.widthAnchor.constraint(equalToConstant: 18).isActive = true
        c1Info.heightAnchor.constraint(equalToConstant: 18).isActive = true
        c1Info.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            presentFundAlertInfoSheet(
                on: self,
                title: "自选基金涨跌提醒",
                subtitle: "自选基金涨跌提醒是当基金净值涨跌幅度达到设定阈值时进行消息提醒",
                previewBanner: "基金净值涨幅已达到你设定目标5%"
            )
        }, for: .touchUpInside)
        let c1Head = UIStackView(arrangedSubviews: [c1Title, c1Info, UIView()])
        c1Head.axis = .horizontal; c1Head.alignment = .center; c1Head.spacing = 4

        let c1Sub = UILabel(); c1Sub.text = "净值提醒在下一个交易日9:00前提醒"; c1Sub.font = .systemFont(ofSize: 12); c1Sub.textColor = .secondaryLabel

        upSwitch.onTintColor = MarketTheme.primaryColor
        downSwitch.onTintColor = MarketTheme.primaryColor
        limitSwitch.onTintColor = MarketTheme.primaryColor

        let upRow = makeInputRow(label: "净值日涨幅超", tf: upTF, pctColor: MarketTheme.upColor, sw: upSwitch)
        let downRow = makeInputRow(label: "净值日跌幅超", tf: downTF, pctColor: MarketTheme.downColor, sw: downSwitch)

        let c1Stack = UIStackView(arrangedSubviews: [c1Head, c1Sub, upRow, downRow])
        c1Stack.axis = .vertical; c1Stack.spacing = 12; c1Stack.translatesAutoresizingMaskIntoConstraints = false
        card1.addSubview(c1Stack)
        NSLayoutConstraint.activate([
            c1Stack.topAnchor.constraint(equalTo: card1.topAnchor, constant: 14),
            c1Stack.bottomAnchor.constraint(equalTo: card1.bottomAnchor, constant: -14),
            c1Stack.leadingAnchor.constraint(equalTo: card1.leadingAnchor, constant: 14),
            c1Stack.trailingAnchor.constraint(equalTo: card1.trailingAnchor, constant: -14),
        ])

        // 卡片 2：单日限额变动提醒（含小提示图标，图1、图2）
        let card2 = UIView()
        card2.backgroundColor = MarketTheme.cardBackground
        card2.layer.cornerRadius = 14
        let c2Title = UILabel(); c2Title.text = "单日限额变动提醒"; c2Title.font = .systemFont(ofSize: 16, weight: .regular)
        let c2Info = UIButton(type: .system)
        c2Info.setImage(UIImage(systemName: "info.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .regular)), for: .normal)
        c2Info.tintColor = .tertiaryLabel
        c2Info.translatesAutoresizingMaskIntoConstraints = false
        c2Info.widthAnchor.constraint(equalToConstant: 18).isActive = true
        c2Info.heightAnchor.constraint(equalToConstant: 18).isActive = true
        c2Info.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            presentFundAlertInfoSheet(
                on: self,
                title: "单日限额变动提醒",
                subtitle: "基金单日限额发生变动时，消息提醒你",
                previewBanner: "基金单日限额上调至5000元"
            )
        }, for: .touchUpInside)
        let c2Row = UIStackView(arrangedSubviews: [c2Title, c2Info, UIView(), limitSwitch])
        c2Row.axis = .horizontal; c2Row.alignment = .center; c2Row.spacing = 4; c2Row.translatesAutoresizingMaskIntoConstraints = false
        card2.addSubview(c2Row)
        NSLayoutConstraint.activate([
            c2Row.topAnchor.constraint(equalTo: card2.topAnchor, constant: 14),
            c2Row.bottomAnchor.constraint(equalTo: card2.bottomAnchor, constant: -14),
            c2Row.leadingAnchor.constraint(equalTo: card2.leadingAnchor, constant: 14),
            c2Row.trailingAnchor.constraint(equalTo: card2.trailingAnchor, constant: -14),
        ])

        // 卡片 3：查看更多提醒 -> MarketFundReminderHubViewController
        let card3 = UIControl()
        card3.backgroundColor = MarketTheme.cardBackground
        card3.layer.cornerRadius = 14
        let c3Title = UILabel(); c3Title.text = "查看更多提醒"; c3Title.font = .systemFont(ofSize: 15.5, weight: .regular)
        let c3Arrow = UIImageView(image: UIImage(systemName: "chevron.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .regular)))
        c3Arrow.tintColor = .tertiaryLabel
        let c3Row = UIStackView(arrangedSubviews: [c3Title, UIView(), c3Arrow])
        c3Row.axis = .horizontal; c3Row.alignment = .center; c3Row.isUserInteractionEnabled = false; c3Row.translatesAutoresizingMaskIntoConstraints = false
        card3.addSubview(c3Row)
        NSLayoutConstraint.activate([
            c3Row.topAnchor.constraint(equalTo: card3.topAnchor, constant: 15),
            c3Row.bottomAnchor.constraint(equalTo: card3.bottomAnchor, constant: -15),
            c3Row.leadingAnchor.constraint(equalTo: card3.leadingAnchor, constant: 14),
            c3Row.trailingAnchor.constraint(equalTo: card3.trailingAnchor, constant: -14),
        ])
        card3.addAction(UIAction { [weak self] _ in
            self?.navigationController?.pushViewController(MarketFundReminderHubViewController(), animated: true)
        }, for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [nameLbl, navLbl, card1, card2, card3])
        stack.axis = .vertical; stack.spacing = 12; stack.translatesAutoresizingMaskIntoConstraints = false
        stack.setCustomSpacing(4, after: nameLbl)
        stack.setCustomSpacing(16, after: navLbl)
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 14),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),
        ])
    }

    private func makeInputRow(label: String, tf: UITextField, pctColor: UIColor, sw: UISwitch) -> UIView {
        let lbl = UILabel(); lbl.text = label; lbl.font = .systemFont(ofSize: 15)
        tf.placeholder = "0"
        tf.keyboardType = .decimalPad
        tf.textAlignment = .right
        tf.font = .monospacedDigitSystemFont(ofSize: 15, weight: .regular)
        tf.widthAnchor.constraint(equalToConstant: 56).isActive = true
        let pct = UILabel(); pct.text = "%"; pct.font = .systemFont(ofSize: 15, weight: .medium); pct.textColor = pctColor
        let row = UIStackView(arrangedSubviews: [lbl, UIView(), tf, pct, sw])
        row.axis = .horizontal; row.alignment = .center; row.spacing = 8
        return row
    }
}
