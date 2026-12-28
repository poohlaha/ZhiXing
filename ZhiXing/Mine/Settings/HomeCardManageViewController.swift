import UIKit

/// 首页卡片管理页（支持拖动排序、删除隐藏、重新添加与恢复默认；可通过「设置 → 首页卡片」或首页长按任意卡片进入）
final class HomeCardManageViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private var visibleCards: [HomeCardID] = []
    private var hiddenCards: [HomeCardID] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "首页卡片"
        view.backgroundColor = SettingsStyle.pageBackgroundColor

        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "重置",
            style: .plain,
            target: self,
            action: #selector(handleReset)
        )
        navigationItem.rightBarButtonItem?.tintColor = AppTheme.primaryColor

        visibleCards = HomeCardStore.shared.visibleCards()
        hiddenCards = HomeCardStore.shared.hiddenCards()

        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.delegate = self
        tableView.isEditing = true
        tableView.allowsSelectionDuringEditing = true
        tableView.rowHeight = 60
        tableView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    @objc private func handleReset() {
        HomeCardStore.shared.reset()
        visibleCards = HomeCardStore.shared.visibleCards()
        hiddenCards = HomeCardStore.shared.hiddenCards()
        tableView.reloadData()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private func persist() {
        HomeCardStore.shared.save(visible: visibleCards, hidden: hiddenCards)
    }

    // MARK: - UITableViewDataSource

    func numberOfSections(in _: UITableView) -> Int {
        2
    }

    func tableView(_: UITableView, titleForHeaderInSection section: Int) -> String? {
        section == 0 ? "已显示（按住右侧拖动排序）" : "可添加卡片"
    }

    func tableView(_: UITableView, titleForFooterInSection section: Int) -> String? {
        if section == 0 {
            return "提示：在首页长按任意卡片也可快速进入管理。"
        }
        return hiddenCards.isEmpty ? "所有卡片均已添加到首页。" : nil
    }

    func tableView(_: UITableView, numberOfRowsInSection section: Int) -> Int {
        section == 0 ? visibleCards.count : hiddenCards.count
    }

    func tableView(_: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        cell.backgroundColor = SettingsStyle.cardBackgroundColor
        cell.selectionStyle = .none

        let card = indexPath.section == 0 ? visibleCards[indexPath.row] : hiddenCards[indexPath.row]
        cell.imageView?.image = UIImage(
            systemName: card.iconName,
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .medium)
        )
        cell.imageView?.tintColor = indexPath.section == 0 ? AppTheme.primaryColor : .secondaryLabel
        cell.textLabel?.text = card.title
        cell.textLabel?.font = .systemFont(ofSize: 15.5, weight: .medium)
        cell.detailTextLabel?.text = card.subtitle
        cell.detailTextLabel?.font = .systemFont(ofSize: 12)
        cell.detailTextLabel?.textColor = .secondaryLabel
        return cell
    }

    // MARK: - 编辑 / 拖动排序

    func tableView(_: UITableView, editingStyleForRowAt indexPath: IndexPath) -> UITableViewCell.EditingStyle {
        if indexPath.section == 0 {
            return visibleCards.count > 1 ? .delete : .none
        }
        return .insert
    }

    func tableView(_: UITableView, titleForDeleteConfirmationButtonForRowAt _: IndexPath) -> String? {
        "移除"
    }

    func tableView(_: UITableView, canMoveRowAt indexPath: IndexPath) -> Bool {
        indexPath.section == 0
    }

    func tableView(_: UITableView, targetIndexPathForMoveFromRowAt _: IndexPath, toProposedIndexPath proposedDestinationIndexPath: IndexPath) -> IndexPath {
        if proposedDestinationIndexPath.section != 0 {
            return IndexPath(row: max(visibleCards.count - 1, 0), section: 0)
        }
        return proposedDestinationIndexPath
    }

    func tableView(_: UITableView, moveRowAt sourceIndexPath: IndexPath, to destinationIndexPath: IndexPath) {
        guard sourceIndexPath.section == 0, destinationIndexPath.section == 0 else { return }
        let moved = visibleCards.remove(at: sourceIndexPath.row)
        visibleCards.insert(moved, at: destinationIndexPath.row)
        persist()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        if editingStyle == .delete, indexPath.section == 0 {
            let item = visibleCards.remove(at: indexPath.row)
            hiddenCards.insert(item, at: 0)
            tableView.performBatchUpdates {
                tableView.deleteRows(at: [indexPath], with: .fade)
                tableView.insertRows(at: [IndexPath(row: 0, section: 1)], with: .fade)
            }
            if let footer = tableView.footerView(forSection: 1) {
                footer.textLabel?.text = nil
            }
            persist()
        } else if editingStyle == .insert, indexPath.section == 1 {
            let item = hiddenCards.remove(at: indexPath.row)
            let destRow = visibleCards.count
            visibleCards.append(item)
            tableView.performBatchUpdates {
                tableView.deleteRows(at: [indexPath], with: .fade)
                tableView.insertRows(at: [IndexPath(row: destRow, section: 0)], with: .fade)
            }
            persist()
        }
    }
}
