import UIKit

/// 动效与交互统一样式设置（下拉刷新样式、底部导航栏样式、页面加载效果等集中管理）
final class InteractionStyleSettingsViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)

    // 实时预览卡片（点击加载效果时短暂浮现，便于直观对比）
    private let previewOverlay = UIView()
    private let previewCard = UIView()
    private let previewLoadingView = WebLoadingView()
    private let previewTitleLabel = UILabel()
    private var previewDismissTask: DispatchWorkItem?

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "动效与交互"
        view.backgroundColor = SettingsStyle.pageBackgroundColor

        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = 62
        tableView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        setupPreviewOverlay()
    }

    private func setupPreviewOverlay() {
        previewOverlay.backgroundColor = UIColor.black.withAlphaComponent(0.28)
        previewOverlay.alpha = 0
        previewOverlay.isHidden = true
        previewOverlay.translatesAutoresizingMaskIntoConstraints = false
        previewOverlay.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(dismissPreview)))
        view.addSubview(previewOverlay)

        previewCard.backgroundColor = .systemBackground
        previewCard.layer.cornerRadius = 22
        previewCard.layer.shadowColor = UIColor.black.cgColor
        previewCard.layer.shadowOpacity = 0.20
        previewCard.layer.shadowRadius = 18
        previewCard.layer.shadowOffset = CGSize(width: 0, height: 8)
        previewCard.clipsToBounds = true
        previewCard.zx_configureGlassSurface(
            cornerRadius: 22,
            level: .modal,
            solidBackground: .systemBackground,
            showsShadow: false
        )
        previewCard.translatesAutoresizingMaskIntoConstraints = false
        previewOverlay.addSubview(previewCard)

        previewLoadingView.usesTransparentBackground = true
        previewLoadingView.translatesAutoresizingMaskIntoConstraints = false
        previewCard.addSubview(previewLoadingView)

        previewTitleLabel.font = .systemFont(ofSize: 13.5, weight: .semibold)
        previewTitleLabel.textColor = .secondaryLabel
        previewTitleLabel.textAlignment = .center
        previewTitleLabel.translatesAutoresizingMaskIntoConstraints = false
        previewCard.addSubview(previewTitleLabel)

        NSLayoutConstraint.activate([
            previewOverlay.topAnchor.constraint(equalTo: view.topAnchor),
            previewOverlay.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            previewOverlay.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            previewOverlay.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            previewCard.centerXAnchor.constraint(equalTo: previewOverlay.centerXAnchor),
            previewCard.centerYAnchor.constraint(equalTo: previewOverlay.centerYAnchor),
            previewCard.widthAnchor.constraint(equalToConstant: 248),
            previewCard.heightAnchor.constraint(equalToConstant: 230),

            previewLoadingView.topAnchor.constraint(equalTo: previewCard.topAnchor, constant: 12),
            previewLoadingView.leadingAnchor.constraint(equalTo: previewCard.leadingAnchor),
            previewLoadingView.trailingAnchor.constraint(equalTo: previewCard.trailingAnchor),
            previewLoadingView.bottomAnchor.constraint(equalTo: previewTitleLabel.topAnchor, constant: -4),

            previewTitleLabel.leadingAnchor.constraint(equalTo: previewCard.leadingAnchor, constant: 12),
            previewTitleLabel.trailingAnchor.constraint(equalTo: previewCard.trailingAnchor, constant: -12),
            previewTitleLabel.bottomAnchor.constraint(equalTo: previewCard.bottomAnchor, constant: -14),
        ])
    }

    private func showLoadingPreview(_ style: LoadingStyle) {
        previewDismissTask?.cancel()
        previewTitleLabel.text = "\(style.title) · 加载中"
        previewCard.zx_refreshGlassSurfaceIfNeeded()
        previewOverlay.isHidden = false
        previewLoadingView.startPreviewSimulation(style: style) { [weak self] in
            guard let self else { return }
            self.previewTitleLabel.text = "\(style.title) · 加载完成"
            let task = DispatchWorkItem { [weak self] in
                self?.dismissPreview()
            }
            self.previewDismissTask = task
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: task)
        }
        UIView.animate(withDuration: 0.2) {
            self.previewOverlay.alpha = 1
        }
    }

    @objc private func dismissPreview() {
        previewDismissTask?.cancel()
        previewLoadingView.stopAnimating(animated: false)
        UIView.animate(withDuration: 0.18) {
            self.previewOverlay.alpha = 0
        } completion: { _ in
            self.previewOverlay.isHidden = true
        }
    }

    func numberOfSections(in _: UITableView) -> Int {
        3
    }

    func tableView(_: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch section {
        case 0: return "下拉刷新样式"
        case 1: return "底部导航样式"
        default: return "页面加载效果"
        }
    }

    func tableView(_: UITableView, titleForFooterInSection section: Int) -> String? {
        switch section {
        case 0: return "选择后立即在全局列表页面生效。"
        case 1: return "共 10 款（默认 + 9 款动效悬浮导航），切换后立即生效。"
        default: return "共 7 款（知行文字 + 6 款视频动效），点击即可预览并全局生效。"
        }
    }

    func tableView(_: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch section {
        case 0: return PullRefreshStyle.allCases.count
        case 1: return TabBarStyle.allCases.count
        default: return LoadingStyle.allCases.count
        }
    }

    func tableView(_: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        cell.backgroundColor = SettingsStyle.cardBackgroundColor
        cell.textLabel?.font = .systemFont(ofSize: 15.5, weight: .medium)
        cell.detailTextLabel?.font = .systemFont(ofSize: 12)
        cell.detailTextLabel?.textColor = .secondaryLabel
        cell.tintColor = AppTheme.primaryColor

        switch indexPath.section {
        case 0:
            let style = PullRefreshStyle.allCases[indexPath.row]
            cell.textLabel?.text = style.title
            cell.detailTextLabel?.text = style.subtitle
            let iconName: String = {
                switch style {
                case .waterDrop: return "drop.fill"
                case .elastic: return "rectangle.topthird.inset.filled"
                case .system: return "arrow.clockwise"
                }
            }()
            cell.imageView?.image = UIImage(
                systemName: iconName,
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .medium)
            )
            cell.imageView?.tintColor = style.usesCustomShape ? AppTheme.primaryColor : .secondaryLabel
            cell.accessoryType = AppInteractionStyleManager.shared.refreshStyle == style ? .checkmark : .none
        case 1:
            let style = TabBarStyle.allCases[indexPath.row]
            cell.textLabel?.text = style.title
            cell.detailTextLabel?.text = style.subtitle
            cell.imageView?.image = UIImage(
                systemName: style.iconName,
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 16.5, weight: .medium)
            )
            cell.imageView?.tintColor = style == .system ? .secondaryLabel : AppTheme.primaryColor
            cell.accessoryType = AppInteractionStyleManager.shared.tabBarStyle == style ? .checkmark : .none
        default:
            let style = LoadingStyle.allCases[indexPath.row]
            cell.textLabel?.text = style.title
            cell.detailTextLabel?.text = style.subtitle
            cell.imageView?.image = UIImage(
                systemName: style.iconName,
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 16.5, weight: .medium)
            )
            cell.imageView?.tintColor = style == .brandShimmer ? .secondaryLabel : AppTheme.primaryColor
            cell.accessoryType = AppInteractionStyleManager.shared.loadingStyle == style ? .checkmark : .none
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        switch indexPath.section {
        case 0:
            AppInteractionStyleManager.shared.refreshStyle = PullRefreshStyle.allCases[indexPath.row]
        case 1:
            AppInteractionStyleManager.shared.tabBarStyle = TabBarStyle.allCases[indexPath.row]
        default:
            let chosen = LoadingStyle.allCases[indexPath.row]
            AppInteractionStyleManager.shared.loadingStyle = chosen
            showLoadingPreview(chosen)
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        tableView.reloadData()
    }
}
