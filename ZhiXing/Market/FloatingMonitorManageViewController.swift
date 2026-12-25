//
//  FloatingMonitorManageViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/21.
//

import UIKit

/// 盯盘管理页（参考「自选管理」样式：顶部单个添加按钮 + 列表左侧红圆减号删除 + 编辑图标改名 + 右侧三横杠直接拖动排序）
final class FloatingMonitorManageViewController: UIViewController {
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let headerRowView = UIView()
    private let emptyContainer = UIStackView()
    private let enabledSwitch = UISwitch()
    private let islandSwitch = UISwitch()
    private let notifyBarSwitch = UISwitch()
    private var rippleButtons: [(FloatingMonitorRippleStyle, UIButton)] = []
    private var items: [FloatingMonitorItem] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = MarketTheme.pageBackground
        setupCustomNavigationBar(title: "盯盘管理")
        setupLayout()
        reloadData()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(reloadData),
            name: FloatingMonitorStore.didChangeNotification,
            object: nil
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    private func setupLayout() {
        // 顶部配置卡片：显示悬浮盯盘球开关 + 悬浮球光波样式选择
        let prefCard = UIView()
        prefCard.backgroundColor = MarketTheme.cardBackground
        prefCard.layer.cornerRadius = 14
        prefCard.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(prefCard)

        let switchTitle = UILabel()
        switchTitle.text = "显示悬浮盯盘球"
        switchTitle.font = .systemFont(ofSize: 14.5, weight: .medium)
        switchTitle.textColor = .label

        enabledSwitch.isOn = FloatingMonitorStore.shared.isEnabled
        enabledSwitch.onTintColor = MarketTheme.primaryColor
        enabledSwitch.addTarget(self, action: #selector(handleToggleEnabled(_:)), for: .valueChanged)

        let switchRow = UIStackView(arrangedSubviews: [switchTitle, UIView(), enabledSwitch])
        switchRow.axis = .horizontal
        switchRow.alignment = .center

        let islandSep = UIView()
        islandSep.backgroundColor = UIColor.separator.withAlphaComponent(0.22)
        islandSep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale).isActive = true

        let islandTitle = UILabel()
        islandTitle.text = "在灵动岛上显示"
        islandTitle.font = .systemFont(ofSize: 14.5, weight: .medium)
        islandTitle.textColor = .label
        islandSwitch.isOn = FloatingMonitorStore.shared.showInDynamicIsland
        islandSwitch.onTintColor = MarketTheme.primaryColor
        islandSwitch.addTarget(self, action: #selector(handleToggleIsland(_:)), for: .valueChanged)
        let islandRow = UIStackView(arrangedSubviews: [islandTitle, UIView(), islandSwitch])
        islandRow.axis = .horizontal
        islandRow.alignment = .center

        let notifySep = UIView()
        notifySep.backgroundColor = UIColor.separator.withAlphaComponent(0.22)
        notifySep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale).isActive = true

        let notifyTitle = UILabel()
        notifyTitle.text = "在通知栏显示"
        notifyTitle.font = .systemFont(ofSize: 14.5, weight: .medium)
        notifyTitle.textColor = .label
        notifyBarSwitch.isOn = FloatingMonitorStore.shared.showInNotificationBar
        notifyBarSwitch.onTintColor = MarketTheme.primaryColor
        notifyBarSwitch.addTarget(self, action: #selector(handleToggleNotifyBar(_:)), for: .valueChanged)
        let notifyRow = UIStackView(arrangedSubviews: [notifyTitle, UIView(), notifyBarSwitch])
        notifyRow.axis = .horizontal
        notifyRow.alignment = .center

        let prefSep = UIView()
        prefSep.backgroundColor = UIColor.separator.withAlphaComponent(0.22)
        prefSep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale).isActive = true

        let rippleTitle = UILabel()
        rippleTitle.text = "悬浮球光波效果"
        rippleTitle.font = .systemFont(ofSize: 13.5, weight: .regular)
        rippleTitle.textColor = .secondaryLabel

        let rippleStack = UIStackView()
        rippleStack.axis = .horizontal
        rippleStack.distribution = .fillEqually
        rippleStack.spacing = 8
        rippleButtons.removeAll()
        for style in FloatingMonitorRippleStyle.allCases {
            let btn = UIButton(type: .custom)
            btn.setTitle(style.displayName, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 12, weight: .medium)
            btn.layer.cornerRadius = 14
            btn.heightAnchor.constraint(equalToConstant: 28).isActive = true
            btn.addAction(UIAction { [weak self] _ in
                FloatingMonitorStore.shared.rippleStyle = style
                self?.refreshRippleSelectionUI()
            }, for: .touchUpInside)
            rippleButtons.append((style, btn))
            rippleStack.addArrangedSubview(btn)
        }
        refreshRippleSelectionUI()

        let prefStack = UIStackView(arrangedSubviews: [switchRow, islandSep, islandRow, notifySep, notifyRow, prefSep, rippleTitle, rippleStack])
        prefStack.axis = .vertical
        prefStack.spacing = 10
        prefStack.translatesAutoresizingMaskIntoConstraints = false
        prefCard.addSubview(prefStack)
        NSLayoutConstraint.activate([
            prefStack.topAnchor.constraint(equalTo: prefCard.topAnchor, constant: 12),
            prefStack.leadingAnchor.constraint(equalTo: prefCard.leadingAnchor, constant: 14),
            prefStack.trailingAnchor.constraint(equalTo: prefCard.trailingAnchor, constant: -14),
            prefStack.bottomAnchor.constraint(equalTo: prefCard.bottomAnchor, constant: -12),
        ])

        let addBtn = UIButton(type: .system)
        addBtn.setTitle("＋ 添加盯盘标的", for: .normal)
        addBtn.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
        addBtn.setTitleColor(.label, for: .normal)
        addBtn.backgroundColor = MarketTheme.cardBackground
        addBtn.layer.cornerRadius = 10
        addBtn.translatesAutoresizingMaskIntoConstraints = false
        addBtn.addTarget(self, action: #selector(addTapped), for: .touchUpInside)
        view.addSubview(addBtn)

        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 14
        card.clipsToBounds = true
        card.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(card)

        // 表头（标的名称 | 改名 | 排序）
        headerRowView.translatesAutoresizingMaskIntoConstraints = false
        let hName = makeHeaderLbl("标的名称")
        let hRename = makeHeaderLbl("改名")
        let hSort = makeHeaderLbl("排序")
        let hRight = UIStackView(arrangedSubviews: [hRename, hSort])
        hRight.axis = .horizontal
        hRight.spacing = 24
        let hStack = UIStackView(arrangedSubviews: [hName, UIView(), hRight])
        hStack.axis = .horizontal
        hStack.alignment = .center
        hStack.translatesAutoresizingMaskIntoConstraints = false
        headerRowView.addSubview(hStack)
        card.addSubview(headerRowView)

        tableView.dataSource = self
        tableView.delegate = self
        tableView.isEditing = true
        tableView.allowsSelectionDuringEditing = true
        tableView.separatorStyle = .none
        tableView.rowHeight = 56
        tableView.backgroundColor = MarketTheme.cardBackground
        tableView.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(tableView)

        // 空状态视图
        let emptyIcon = UIImageView(
            image: UIImage(
                systemName: "waveform.path.ecg",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 34, weight: .light)
            )
        )
        emptyIcon.tintColor = .tertiaryLabel
        let emptyTitle = UILabel()
        emptyTitle.text = "暂无盯盘标的"
        emptyTitle.font = .systemFont(ofSize: 15, weight: .medium)
        emptyTitle.textColor = .secondaryLabel
        let emptySub = UILabel()
        emptySub.text = "点击上方「＋ 添加盯盘标的」添加股票或指数"
        emptySub.font = .systemFont(ofSize: 12.5)
        emptySub.textColor = .tertiaryLabel

        emptyContainer.axis = .vertical
        emptyContainer.alignment = .center
        emptyContainer.spacing = 8
        emptyContainer.addArrangedSubview(emptyIcon)
        emptyContainer.addArrangedSubview(emptyTitle)
        emptyContainer.addArrangedSubview(emptySub)
        emptyContainer.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(emptyContainer)

        NSLayoutConstraint.activate([
            prefCard.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            prefCard.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
            prefCard.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),

            addBtn.topAnchor.constraint(equalTo: prefCard.bottomAnchor, constant: 10),
            addBtn.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
            addBtn.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),
            addBtn.heightAnchor.constraint(equalToConstant: 44),

            card.topAnchor.constraint(equalTo: addBtn.bottomAnchor, constant: 10),
            card.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
            card.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),
            card.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12),

            headerRowView.topAnchor.constraint(equalTo: card.topAnchor),
            headerRowView.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            headerRowView.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            headerRowView.heightAnchor.constraint(equalToConstant: 36),

            hStack.leadingAnchor.constraint(equalTo: headerRowView.leadingAnchor, constant: 16),
            hStack.trailingAnchor.constraint(equalTo: headerRowView.trailingAnchor, constant: -16),
            hStack.centerYAnchor.constraint(equalTo: headerRowView.centerYAnchor),

            tableView.topAnchor.constraint(equalTo: headerRowView.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: card.bottomAnchor),

            emptyContainer.centerXAnchor.constraint(equalTo: card.centerXAnchor),
            emptyContainer.centerYAnchor.constraint(equalTo: card.centerYAnchor),
        ])
    }

    private func makeHeaderLbl(_ text: String) -> UILabel {
        let l = UILabel()
        l.text = text
        l.font = .systemFont(ofSize: 12)
        l.textColor = .secondaryLabel
        return l
    }

    @objc private func handleToggleEnabled(_ sender: UISwitch) {
        FloatingMonitorStore.shared.isEnabled = sender.isOn
    }

    @objc private func handleToggleIsland(_ sender: UISwitch) {
        FloatingMonitorStore.shared.showInDynamicIsland = sender.isOn
    }

    @objc private func handleToggleNotifyBar(_ sender: UISwitch) {
        FloatingMonitorStore.shared.showInNotificationBar = sender.isOn
    }

    private func refreshRippleSelectionUI() {
        let active = FloatingMonitorStore.shared.rippleStyle
        for (style, btn) in rippleButtons {
            let isSelected = style == active
            btn.backgroundColor = isSelected ? MarketTheme.primaryColor : MarketTheme.softFill
            btn.setTitleColor(isSelected ? .white : .secondaryLabel, for: .normal)
        }
    }

    @objc private func reloadData() {
        enabledSwitch.isOn = FloatingMonitorStore.shared.isEnabled
        islandSwitch.isOn = FloatingMonitorStore.shared.showInDynamicIsland
        notifyBarSwitch.isOn = FloatingMonitorStore.shared.showInNotificationBar
        refreshRippleSelectionUI()
        items = FloatingMonitorStore.shared.loadItems()
        let isEmpty = items.isEmpty
        headerRowView.isHidden = isEmpty
        tableView.isHidden = isEmpty
        emptyContainer.isHidden = !isEmpty
        tableView.reloadData()
    }

    @objc private func addTapped() {
        let picker = FloatingMonitorSearchPickerViewController()
        picker.onSelect = { quote in
            FloatingMonitorStore.shared.add(quote: quote)
        }
        let nav = CommonNavigationController(rootViewController: picker)
        present(nav, animated: true)
    }

    private func presentRenameAlert(for item: FloatingMonitorItem) {
        let alert = UIAlertController(
            title: "修改盯盘名称",
            message: "\(item.quote.name) (\(item.quote.code))",
            preferredStyle: .alert
        )
        alert.addTextField { tf in
            tf.placeholder = "留空则恢复默认名称"
            tf.text = item.customName ?? item.quote.name
            tf.clearButtonMode = .whileEditing
        }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "保存", style: .default) { _ in
            let text = alert.textFields?.first?.text
            let resolved = (text?.trimmingCharacters(in: .whitespacesAndNewlines) == item.quote.name) ? nil : text
            FloatingMonitorStore.shared.updateCustomName(id: item.id, customName: resolved)
        })
        present(alert, animated: true)
    }
}

extension FloatingMonitorManageViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int {
        items.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cellId = "MonitorManageEditCell"
        let cell = (tableView.dequeueReusableCell(withIdentifier: cellId) as? FloatingMonitorManageCell)
            ?? FloatingMonitorManageCell(style: .default, reuseIdentifier: cellId)
        let item = items[indexPath.row]
        cell.configure(item: item) { [weak self] in
            self?.presentRenameAlert(for: item)
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        presentRenameAlert(for: items[indexPath.row])
    }

    func tableView(_: UITableView, editingStyleForRowAt _: IndexPath) -> UITableViewCell.EditingStyle {
        .delete
    }

    func tableView(_: UITableView, canMoveRowAt _: IndexPath) -> Bool {
        true
    }

    func tableView(_: UITableView, moveRowAt sourceIndexPath: IndexPath, to destinationIndexPath: IndexPath) {
        FloatingMonitorStore.shared.move(from: sourceIndexPath.row, to: destinationIndexPath.row)
    }

    func tableView(
        _: UITableView,
        commit editingStyle: UITableViewCell.EditingStyle,
        forRowAt indexPath: IndexPath
    ) {
        if editingStyle == .delete {
            FloatingMonitorStore.shared.remove(at: indexPath.row)
        }
    }
}

/// 盯盘管理单元格（配合 tableView.isEditing = true，左侧自动展示红圆减号，右侧自动展示三横杠排序，中间附带改名图标）
private final class FloatingMonitorManageCell: UITableViewCell {
    private let nameLbl = UILabel()
    private let codeLbl = UILabel()
    private let editBtn = UIButton(type: .system)
    private var onEditTap: (() -> Void)?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = MarketTheme.cardBackground
        selectionStyle = .none

        nameLbl.font = .systemFont(ofSize: 15, weight: .regular)
        nameLbl.textColor = .label
        nameLbl.lineBreakMode = .byTruncatingTail

        codeLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
        codeLbl.textColor = .tertiaryLabel

        let textStack = UIStackView(arrangedSubviews: [nameLbl, codeLbl])
        textStack.axis = .vertical
        textStack.spacing = 2
        textStack.translatesAutoresizingMaskIntoConstraints = false

        editBtn.setImage(
            UIImage(systemName: "square.and.pencil", withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .regular)),
            for: .normal
        )
        editBtn.tintColor = .secondaryLabel
        editBtn.translatesAutoresizingMaskIntoConstraints = false
        editBtn.addTarget(self, action: #selector(editTapped), for: .touchUpInside)

        contentView.addSubview(textStack)
        contentView.addSubview(editBtn)

        NSLayoutConstraint.activate([
            editBtn.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -14),
            editBtn.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            editBtn.widthAnchor.constraint(equalToConstant: 32),
            editBtn.heightAnchor.constraint(equalToConstant: 32),

            textStack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 4),
            textStack.trailingAnchor.constraint(lessThanOrEqualTo: editBtn.leadingAnchor, constant: -10),
            textStack.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(item: FloatingMonitorItem, onEdit: @escaping () -> Void) {
        nameLbl.text = item.displayName
        codeLbl.text = item.quote.code
        onEditTap = onEdit
    }

    @objc private func editTapped() {
        onEditTap?()
    }
}

/// 添加盯盘标的搜索选择器
private final class FloatingMonitorSearchPickerViewController: UIViewController, UISearchBarDelegate, UITableViewDataSource, UITableViewDelegate {
    var onSelect: ((MarketQuote) -> Void)?

    private let searchBar = UISearchBar()
    private let tableView = UITableView(frame: .zero, style: .plain)
    private var results: [MarketQuote] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = MarketTheme.pageBackground
        let closeBtn = UIButton(type: .system)
        closeBtn.setTitle("关闭", for: .normal)
        closeBtn.setTitleColor(MarketTheme.primaryColor, for: .normal)
        closeBtn.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        setupCustomNavigationBar(title: "添加盯盘标的", showsBackButton: false, rightCustomView: closeBtn)

        MarketTheme.styleStockSearchBar(searchBar, placeholder: "输入代码、名称或拼音（如 茅台、NVDA、N225）")
        searchBar.delegate = self
        searchBar.translatesAutoresizingMaskIntoConstraints = false

        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = 56
        tableView.keyboardDismissMode = .onDrag
        tableView.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(searchBar)
        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            searchBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 6),
            searchBar.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            searchBar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            searchBar.heightAnchor.constraint(equalToConstant: 44),

            tableView.topAnchor.constraint(equalTo: searchBar.bottomAnchor, constant: 6),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        results = Array(MarketService.shared.allIndicesCatalog.prefix(15))
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
    }

    func searchBar(_: UISearchBar, textDidChange searchText: String) {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.isEmpty {
            results = Array(MarketService.shared.allIndicesCatalog.prefix(15))
            tableView.reloadData()
            return
        }
        MarketService.shared.search(keyword: q) { [weak self] found in
            self?.results = found.filter { $0.kind != .fund && !$0.id.hasPrefix("fund_") }
            self?.tableView.reloadData()
        }
    }

    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int {
        results.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cellId = "PickerCell"
        let cell = tableView.dequeueReusableCell(withIdentifier: cellId)
            ?? UITableViewCell(style: .subtitle, reuseIdentifier: cellId)
        let q = results[indexPath.row]
        cell.backgroundColor = .clear
        cell.textLabel?.text = q.name
        cell.textLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        cell.detailTextLabel?.text = "\(q.marketRegionTag.map { "[\($0)] " } ?? "")\(q.code)"
        cell.detailTextLabel?.textColor = .secondaryLabel
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        onSelect?(results[indexPath.row])
        dismiss(animated: true)
    }
}
