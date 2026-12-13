//
//  WeatherCityManagementViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import UIKit

/// 城市管理与切换页面
/// 支持 GPS 当前定位、中文/全球城市搜索、已关注城市管理、热门城市与右侧竖排 A-Z 全部城市索引
/// 全面适配浅色与深色模式
final class WeatherCityManagementViewController: UIViewController {
    var onSelectCity: ((WeatherCity) -> Void)?

    private var savedCities: [WeatherCity] = []
    private var activeCityId: String = ""
    private var searchResults: [WeatherCity] = []
    private var isSearching = false
    private var isLocating = false
    private var searchWorkItem: DispatchWorkItem?

    private let allGroups = WeatherCityCatalog.allGroups
    private let fixedSectionCount = 3 // 0: 定位, 1: 已关注, 2: 热门

    private let searchContainerView = UIView()
    private let searchTextField = UITextField()
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let indexHUDLabel = UILabel()
    private let selectionFeedback = UISelectionFeedbackGenerator()
    private var hideHUDWorkItem: DispatchWorkItem?

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = SettingsStyle.pageBackgroundColor
        setupNavigationBar()
        setupSearchBar()
        setupTableView()
        setupIndexHUD()
        reloadCityState()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        reloadCityState()
    }

    private func setupNavigationBar() {
        navigationItem.largeTitleDisplayMode = .never
        setupCustomNavigationBar(title: "城市管理")
    }

    private func setupSearchBar() {
        searchContainerView.backgroundColor = SettingsStyle.cardBackgroundColor
        searchContainerView.layer.cornerRadius = 12
        searchContainerView.translatesAutoresizingMaskIntoConstraints = false

        let icon = UIImageView(image: UIImage(systemName: "magnifyingglass"))
        icon.tintColor = .secondaryLabel
        icon.contentMode = .scaleAspectFit
        icon.translatesAutoresizingMaskIntoConstraints = false

        searchTextField.placeholder = "搜索国内或全球城市（如 北京、东京）"
        searchTextField.font = .systemFont(ofSize: 14)
        searchTextField.textColor = .label
        searchTextField.clearButtonMode = .whileEditing
        searchTextField.returnKeyType = .search
        searchTextField.delegate = self
        searchTextField.addTarget(self, action: #selector(searchTextChanged), for: .editingChanged)
        searchTextField.translatesAutoresizingMaskIntoConstraints = false

        searchContainerView.addSubview(icon)
        searchContainerView.addSubview(searchTextField)
        view.addSubview(searchContainerView)

        NSLayoutConstraint.activate([
            searchContainerView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            searchContainerView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            searchContainerView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            searchContainerView.heightAnchor.constraint(equalToConstant: 42),

            icon.leadingAnchor.constraint(equalTo: searchContainerView.leadingAnchor, constant: 12),
            icon.centerYAnchor.constraint(equalTo: searchContainerView.centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: 16),
            icon.heightAnchor.constraint(equalToConstant: 16),

            searchTextField.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 8),
            searchTextField.trailingAnchor.constraint(equalTo: searchContainerView.trailingAnchor, constant: -10),
            searchTextField.topAnchor.constraint(equalTo: searchContainerView.topAnchor),
            searchTextField.bottomAnchor.constraint(equalTo: searchContainerView.bottomAnchor),
        ])
    }

    private func setupTableView() {
        tableView.backgroundColor = SettingsStyle.pageBackgroundColor
        tableView.separatorColor = SettingsStyle.separatorColor
        tableView.sectionIndexColor = AppTheme.primaryColor
        tableView.sectionIndexBackgroundColor = .clear
        tableView.keyboardDismissMode = .onDrag
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(HotCitiesGridCell.self, forCellReuseIdentifier: HotCitiesGridCell.reuseIdentifier)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: searchContainerView.bottomAnchor, constant: 4),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    private func setupIndexHUD() {
        indexHUDLabel.font = .systemFont(ofSize: 32, weight: .bold)
        indexHUDLabel.textColor = .white
        indexHUDLabel.textAlignment = .center
        indexHUDLabel.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.92)
        indexHUDLabel.layer.cornerRadius = 18
        indexHUDLabel.clipsToBounds = true
        indexHUDLabel.alpha = 0
        indexHUDLabel.isUserInteractionEnabled = false
        indexHUDLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(indexHUDLabel)

        NSLayoutConstraint.activate([
            indexHUDLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            indexHUDLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            indexHUDLabel.widthAnchor.constraint(equalToConstant: 72),
            indexHUDLabel.heightAnchor.constraint(equalToConstant: 72),
        ])
    }

    private func showIndexHUD(title: String) {
        if indexHUDLabel.text != title {
            selectionFeedback.selectionChanged()
        }
        indexHUDLabel.text = title
        hideHUDWorkItem?.cancel()

        UIView.animate(withDuration: 0.12) {
            self.indexHUDLabel.alpha = 1
            self.indexHUDLabel.transform = .identity
        }

        let workItem = DispatchWorkItem { [weak self] in
            UIView.animate(withDuration: 0.25) {
                self?.indexHUDLabel.alpha = 0
            }
        }
        hideHUDWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.65, execute: workItem)
    }

    private func reloadCityState() {
        savedCities = WeatherDataStore.shared.savedCities()
        activeCityId = WeatherDataStore.shared.activeCity()?.id ?? ""
        tableView.reloadData()
    }

    // MARK: - 搜索与定位

    @objc private func searchTextChanged() {
        let keyword = searchTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        searchWorkItem?.cancel()

        guard !keyword.isEmpty else {
            isSearching = false
            searchResults = []
            tableView.reloadData()
            return
        }

        isSearching = true
        let workItem = DispatchWorkItem { [weak self] in
            WeatherAPIService.shared.searchCities(query: keyword) { cities in
                guard let self, self.isSearching else { return }
                self.searchResults = cities
                self.tableView.reloadData()
            }
        }
        searchWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: workItem)
    }

    private func triggerGPSLocation() {
        guard !isLocating else { return }
        isLocating = true
        tableView.reloadSections(IndexSet(integer: 0), with: .none)

        WeatherLocationManager.shared.requestCurrentCity { [weak self] result in
            guard let self else { return }
            self.isLocating = false

            switch result {
            case let .success(city):
                self.chooseCity(city)
            case let .failure(error):
                self.tableView.reloadSections(IndexSet(integer: 0), with: .none)
                let alert = UIAlertController(
                    title: "定位提示",
                    message: error.localizedDescription,
                    preferredStyle: .alert
                )
                alert.addAction(UIAlertAction(title: "取消", style: .cancel))
                if case .permissionDenied = error {
                    alert.addAction(UIAlertAction(title: "去设置", style: .default) { _ in
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    })
                }
                self.present(alert, animated: true)
            }
        }
    }

    private func chooseCity(_ city: WeatherCity) {
        WeatherDataStore.shared.setActiveCity(city)
        onSelectCity?(city)
        navigationController?.popViewController(animated: true)
    }

    /// 未收藏的城市先弹出苹果天气同款预览页，点右上角 `+` 才真正添加到收藏；已收藏的直接切换
    private func openCityOrPreview(_ city: WeatherCity) {
        let alreadySaved = savedCities.contains(where: { $0.id == city.id || $0.name == city.name })
        if alreadySaved {
            chooseCity(city)
            return
        }

        searchTextField.resignFirstResponder()
        let previewVC = WeatherViewController(previewCity: city)
        previewVC.modalPresentationStyle = .pageSheet
        if let sheet = previewVC.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = false
        }
        previewVC.onAddPreviewCity = { [weak self] addedCity in
            guard let self else { return }
            self.onSelectCity?(addedCity)
            self.navigationController?.popViewController(animated: true)
        }
        present(previewVC, animated: true)
    }
}

// MARK: - UITextFieldDelegate

extension WeatherCityManagementViewController: UITextFieldDelegate {
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        searchTextChanged()
        return true
    }
}

// MARK: - UITableViewDataSource & UITableViewDelegate

extension WeatherCityManagementViewController: UITableViewDataSource, UITableViewDelegate {
    func numberOfSections(in _: UITableView) -> Int {
        if isSearching {
            return 1
        }
        return fixedSectionCount + allGroups.count
    }

    func tableView(_: UITableView, titleForHeaderInSection section: Int) -> String? {
        if isSearching {
            return searchResults.isEmpty ? "未找到匹配城市" : "搜索结果"
        }
        switch section {
        case 0: return "当前定位"
        case 1: return "已关注城市"
        case 2: return "热门城市"
        default:
            let groupIndex = section - fixedSectionCount
            return allGroups.indices.contains(groupIndex) ? allGroups[groupIndex].letter : nil
        }
    }

    func tableView(_: UITableView, numberOfRowsInSection section: Int) -> Int {
        if isSearching {
            return searchResults.count
        }
        switch section {
        case 0: return 1
        case 1: return savedCities.count
        case 2: return 1
        default:
            let groupIndex = section - fixedSectionCount
            return allGroups.indices.contains(groupIndex) ? allGroups[groupIndex].cities.count : 0
        }
    }

    func sectionIndexTitles(for _: UITableView) -> [String]? {
        if isSearching {
            return nil
        }
        return ["定", "热"] + allGroups.map(\.letter)
    }

    func tableView(_: UITableView, sectionForSectionIndexTitle title: String, at _: Int) -> Int {
        showIndexHUD(title: title)
        if title == "定" { return 0 }
        if title == "热" { return 2 }
        if let groupOffset = allGroups.firstIndex(where: { $0.letter == title }) {
            return fixedSectionCount + groupOffset
        }
        return 0
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if isSearching {
            let cell = makeStandardCityCell(for: tableView)
            let city = searchResults[indexPath.row]
            cell.imageView?.image = UIImage(systemName: "mappin.and.ellipse")
            cell.imageView?.tintColor = AppTheme.primaryColor
            cell.textLabel?.text = city.name
            cell.detailTextLabel?.text = city.region
            cell.accessoryType = .disclosureIndicator
            return cell
        }

        switch indexPath.section {
        case 0:
            let cell = makeStandardCityCell(for: tableView)
            cell.imageView?.image = UIImage(systemName: "location.fill")
            cell.imageView?.tintColor = AppTheme.primaryColor
            cell.textLabel?.text = isLocating ? "正在获取当前位置..." : "使用当前位置"
            if let gpsCity = savedCities.first(where: { $0.isCurrentLocation }) {
                cell.detailTextLabel?.text = "上次定位：\(gpsCity.name)（\(gpsCity.region)）"
            } else {
                cell.detailTextLabel?.text = "点击自动定位并获取当地实时天气"
            }
            cell.accessoryType = .disclosureIndicator
            return cell

        case 1:
            let cell = makeStandardCityCell(for: tableView)
            let city = savedCities[indexPath.row]
            let isCurrent = city.id == activeCityId
            let cached = WeatherDataStore.shared.cachedSnapshot(for: city.id)

            cell.imageView?.image = UIImage(systemName: city.isCurrentLocation ? "location.fill" : "building.2")
            cell.imageView?.tintColor = isCurrent ? AppTheme.primaryColor : .secondaryLabel
            cell.textLabel?.text = city.name
            if let cached {
                cell.detailTextLabel?.text = "\(cached.conditionText) · \(cached.temperature)° · \(cached.highTemp)°/\(cached.lowTemp)°"
            } else {
                cell.detailTextLabel?.text = city.region
            }
            cell.accessoryType = isCurrent ? .checkmark : .none
            cell.tintColor = AppTheme.primaryColor
            return cell

        case 2:
            guard let cell = tableView.dequeueReusableCell(
                withIdentifier: HotCitiesGridCell.reuseIdentifier,
                for: indexPath
            ) as? HotCitiesGridCell else {
                return UITableViewCell()
            }
            let activeName = WeatherDataStore.shared.activeCity()?.name ?? ""
            cell.configure(cities: WeatherCityCatalog.hotCities, activeCityName: activeName)
            cell.onSelectCity = { [weak self] city in
                self?.openCityOrPreview(city)
            }
            return cell

        default:
            let cell = makeStandardCityCell(for: tableView)
            let group = allGroups[indexPath.section - fixedSectionCount]
            let city = group.cities[indexPath.row]
            let isCurrent = city.name == WeatherDataStore.shared.activeCity()?.name
            cell.imageView?.image = nil
            cell.textLabel?.text = city.name
            cell.detailTextLabel?.text = city.region
            cell.accessoryType = isCurrent ? .checkmark : .none
            cell.tintColor = AppTheme.primaryColor
            return cell
        }
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)

        if isSearching {
            guard searchResults.indices.contains(indexPath.row) else { return }
            openCityOrPreview(searchResults[indexPath.row])
            return
        }

        switch indexPath.section {
        case 0:
            triggerGPSLocation()
        case 1:
            guard savedCities.indices.contains(indexPath.row) else { return }
            chooseCity(savedCities[indexPath.row])
        case 2:
            break
        default:
            let groupIndex = indexPath.section - fixedSectionCount
            guard allGroups.indices.contains(groupIndex),
                  allGroups[groupIndex].cities.indices.contains(indexPath.row)
            else {
                return
            }
            openCityOrPreview(allGroups[groupIndex].cities[indexPath.row])
        }
    }

    func tableView(_: UITableView, canEditRowAt indexPath: IndexPath) -> Bool {
        !isSearching && indexPath.section == 1 && savedCities.count > 1
    }

    func tableView(
        _: UITableView,
        trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath
    ) -> UISwipeActionsConfiguration? {
        guard !isSearching, indexPath.section == 1, savedCities.count > 1 else {
            return nil
        }
        let city = savedCities[indexPath.row]
        let deleteAction = UIContextualAction(style: .destructive, title: "删除") { [weak self] _, _, done in
            WeatherDataStore.shared.removeCity(id: city.id)
            self?.reloadCityState()
            done(true)
        }
        return UISwipeActionsConfiguration(actions: [deleteAction])
    }

    private func makeStandardCityCell(for tableView: UITableView) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "WeatherCityRowCell")
            ?? UITableViewCell(style: .subtitle, reuseIdentifier: "WeatherCityRowCell")
        cell.backgroundColor = SettingsStyle.cardBackgroundColor
        cell.textLabel?.font = .systemFont(ofSize: 15, weight: .medium)
        cell.textLabel?.textColor = .label
        cell.detailTextLabel?.font = .systemFont(ofSize: 12)
        cell.detailTextLabel?.textColor = .secondaryLabel
        return cell
    }
}

// MARK: - 热门城市 3 列网格 Cell

private final class HotCitiesGridCell: UITableViewCell {
    static let reuseIdentifier = "HotCitiesGridCell"

    var onSelectCity: ((WeatherCity) -> Void)?
    private var cities: [WeatherCity] = []
    private let gridStack = UIStackView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = SettingsStyle.cardBackgroundColor

        gridStack.axis = .vertical
        gridStack.spacing = 8
        gridStack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(gridStack)

        NSLayoutConstraint.activate([
            gridStack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            gridStack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 12),
            gridStack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -12),
            gridStack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -12),
        ])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(cities: [WeatherCity], activeCityName: String) {
        self.cities = cities
        for view in gridStack.arrangedSubviews {
            gridStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }

        let columns = 3
        var idx = 0
        while idx < cities.count {
            let row = UIStackView()
            row.axis = .horizontal
            row.distribution = .fillEqually
            row.spacing = 8

            for col in 0 ..< columns {
                let itemIndex = idx + col
                if itemIndex < cities.count {
                    let city = cities[itemIndex]
                    let isSelected = city.name == activeCityName
                    let btn = UIButton(type: .system)
                    btn.tag = itemIndex
                    btn.setTitle(city.name, for: .normal)
                    btn.titleLabel?.font = .systemFont(ofSize: 13, weight: isSelected ? .semibold : .medium)
                    btn.layer.cornerRadius = 9
                    btn.heightAnchor.constraint(equalToConstant: 34).isActive = true
                    if isSelected {
                        btn.backgroundColor = AppTheme.primaryColor
                        btn.setTitleColor(.white, for: .normal)
                    } else {
                        btn.backgroundColor = .tertiarySystemGroupedBackground
                        btn.setTitleColor(.label, for: .normal)
                    }
                    btn.addTarget(self, action: #selector(cityButtonTapped(_:)), for: .touchUpInside)
                    row.addArrangedSubview(btn)
                } else {
                    row.addArrangedSubview(UIView())
                }
            }

            gridStack.addArrangedSubview(row)
            idx += columns
        }
    }

    @objc private func cityButtonTapped(_ sender: UIButton) {
        guard cities.indices.contains(sender.tag) else { return }
        onSelectCity?(cities[sender.tag])
    }
}
