//
//  SplitScreenSourcePickerViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import UIKit

/// 分屏窗口内容源选择弹窗
/// 支持手动输入网址直达、今日待办、AI 模型列表与收藏网址列表（适配浅色与深色模式）
final class SplitScreenSourcePickerViewController: UIViewController {
    var onSelectSource: ((SplitPaneSource) -> Void)?

    private let sheetTitle: String
    private let currentSource: SplitPaneSource
    private let aiModels: [AIModelItem]
    private let websites: [WebsiteItem]

    private let urlInputContainer = UIView()
    private let urlTextField = UITextField()
    private let urlGoButton = UIButton(type: .system)
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)

    init(title: String, currentSource: SplitPaneSource) {
        sheetTitle = title
        self.currentSource = currentSource
        aiModels = AIModelDataStore.shared.models
        let allSites = WebsiteDataStore.shared.websiteItems
        let favorites = allSites.filter { $0.isFavorite }
        let others = allSites.filter { !$0.isFavorite }
        websites = favorites + others
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = SettingsStyle.pageBackgroundColor
        title = sheetTitle

        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "取消",
            style: .plain,
            target: self,
            action: #selector(cancelTapped)
        )
        navigationItem.rightBarButtonItem?.tintColor = .secondaryLabel

        setupURLBar()
        setupTableView()
    }

    private func setupURLBar() {
        urlInputContainer.backgroundColor = SettingsStyle.cardBackgroundColor
        urlInputContainer.layer.cornerRadius = 12
        urlInputContainer.translatesAutoresizingMaskIntoConstraints = false

        let icon = UIImageView(image: UIImage(systemName: "globe"))
        icon.tintColor = AppTheme.primaryColor
        icon.contentMode = .scaleAspectFit
        icon.translatesAutoresizingMaskIntoConstraints = false

        urlTextField.placeholder = "输入网址直达（如 github.com）"
        urlTextField.font = .systemFont(ofSize: 14)
        urlTextField.textColor = .label
        urlTextField.clearButtonMode = .whileEditing
        urlTextField.keyboardType = .URL
        urlTextField.autocapitalizationType = .none
        urlTextField.autocorrectionType = .no
        urlTextField.returnKeyType = .go
        urlTextField.delegate = self
        urlTextField.translatesAutoresizingMaskIntoConstraints = false

        urlGoButton.setTitle("打开", for: .normal)
        urlGoButton.setTitleColor(.white, for: .normal)
        urlGoButton.titleLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
        urlGoButton.backgroundColor = AppTheme.primaryColor
        urlGoButton.layer.cornerRadius = 8
        urlGoButton.applyContentInsets(UIEdgeInsets(top: 0, left: 12, bottom: 0, right: 12))
        urlGoButton.addTarget(self, action: #selector(openEnteredURL), for: .touchUpInside)
        urlGoButton.translatesAutoresizingMaskIntoConstraints = false

        urlInputContainer.addSubview(icon)
        urlInputContainer.addSubview(urlTextField)
        urlInputContainer.addSubview(urlGoButton)
        view.addSubview(urlInputContainer)

        NSLayoutConstraint.activate([
            urlInputContainer.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            urlInputContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            urlInputContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            urlInputContainer.heightAnchor.constraint(equalToConstant: 44),

            icon.leadingAnchor.constraint(equalTo: urlInputContainer.leadingAnchor, constant: 12),
            icon.centerYAnchor.constraint(equalTo: urlInputContainer.centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: 18),
            icon.heightAnchor.constraint(equalToConstant: 18),

            urlTextField.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 8),
            urlTextField.trailingAnchor.constraint(equalTo: urlGoButton.leadingAnchor, constant: -8),
            urlTextField.topAnchor.constraint(equalTo: urlInputContainer.topAnchor),
            urlTextField.bottomAnchor.constraint(equalTo: urlInputContainer.bottomAnchor),

            urlGoButton.trailingAnchor.constraint(equalTo: urlInputContainer.trailingAnchor, constant: -6),
            urlGoButton.centerYAnchor.constraint(equalTo: urlInputContainer.centerYAnchor),
            urlGoButton.heightAnchor.constraint(equalToConstant: 32),
        ])
    }

    private func setupTableView() {
        tableView.backgroundColor = SettingsStyle.pageBackgroundColor
        tableView.separatorColor = SettingsStyle.separatorColor
        tableView.keyboardDismissMode = .onDrag
        tableView.dataSource = self
        tableView.delegate = self
        tableView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: urlInputContainer.bottomAnchor, constant: 4),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    @objc private func cancelTapped() {
        dismiss(animated: true)
    }

    @objc private func openEnteredURL() {
        let raw = urlTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !raw.isEmpty else { return }

        let normalized: String
        if raw.hasPrefix("http://") || raw.hasPrefix("https://") {
            normalized = raw
        } else {
            normalized = "https://\(raw)"
        }
        let hostTitle = URL(string: normalized)?.host ?? raw
        finishSelection(.web(title: hostTitle, url: normalized))
    }

    private func finishSelection(_ source: SplitPaneSource) {
        dismiss(animated: true) { [weak self] in
            self?.onSelectSource?(source)
        }
    }
}

extension SplitScreenSourcePickerViewController: UITextFieldDelegate {
    func textFieldShouldReturn(_: UITextField) -> Bool {
        openEnteredURL()
        return true
    }
}

extension SplitScreenSourcePickerViewController: UITableViewDataSource, UITableViewDelegate {
    private enum Section: Int, CaseIterable {
        case quickPanel = 0
        case aiModels = 1
        case websites = 2
    }

    func numberOfSections(in _: UITableView) -> Int {
        Section.allCases.count
    }

    func tableView(_: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch Section(rawValue: section) {
        case .quickPanel:
            return "快捷面板"
        case .aiModels:
            return aiModels.isEmpty ? nil : "AI 助手"
        case .websites:
            return websites.isEmpty ? nil : "收藏网址"
        case .none:
            return nil
        }
    }

    func tableView(_: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch Section(rawValue: section) {
        case .quickPanel:
            return 1
        case .aiModels:
            return aiModels.count
        case .websites:
            return websites.count
        case .none:
            return 0
        }
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "SourceCell")
            ?? UITableViewCell(style: .subtitle, reuseIdentifier: "SourceCell")
        cell.backgroundColor = SettingsStyle.cardBackgroundColor
        cell.textLabel?.font = .systemFont(ofSize: 15, weight: .medium)
        cell.textLabel?.textColor = .label
        cell.detailTextLabel?.font = .systemFont(ofSize: 12)
        cell.detailTextLabel?.textColor = .secondaryLabel
        cell.imageView?.tintColor = AppTheme.primaryColor
        cell.tintColor = AppTheme.primaryColor

        switch Section(rawValue: indexPath.section) {
        case .quickPanel:
            cell.imageView?.image = UIImage(systemName: "checkmark.circle.fill")
            cell.textLabel?.text = "今日待办"
            cell.detailTextLabel?.text = "边看资料边记今日待办，实时同步"
            cell.accessoryType = (currentSource == .todayTodo) ? .checkmark : .none

        case .aiModels:
            let model = aiModels[indexPath.row]
            cell.imageView?.image = UIImage(systemName: "sparkles")
            cell.textLabel?.text = model.name
            cell.detailTextLabel?.text = model.url
            let source = SplitPaneSource.aiModel(name: model.name, url: model.url)
            cell.accessoryType = (currentSource == source) ? .checkmark : .none

        case .websites:
            let site = websites[indexPath.row]
            cell.imageView?.image = UIImage(systemName: site.isFavorite ? "star.fill" : "globe")
            cell.imageView?.tintColor = site.isFavorite ? .systemOrange : AppTheme.primaryColor
            cell.textLabel?.text = site.name
            cell.detailTextLabel?.text = site.url
            let source = SplitPaneSource.web(title: site.name, url: site.url)
            cell.accessoryType = (currentSource == source) ? .checkmark : .none

        case .none:
            break
        }

        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        switch Section(rawValue: indexPath.section) {
        case .quickPanel:
            finishSelection(.todayTodo)
        case .aiModels:
            let model = aiModels[indexPath.row]
            finishSelection(.aiModel(name: model.name, url: model.url))
        case .websites:
            let site = websites[indexPath.row]
            finishSelection(.web(title: site.name, url: site.url))
        case .none:
            break
        }
    }
}
