//
//  FloatingWebWindowPanelViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/10.
//

import UIKit

/// 一个保留中的网页阅读窗口
final class FloatingWebWindowItem {
    /// 窗口唯一标识
    let id: UUID

    /// 对应的网址地址（当前浏览页面）
    let websiteURL: String

    /// 对应的一级入口网址（用于历史栈丢失后从二级页面返回一级页面）
    let rootURL: String

    /// 网页名称
    let title: String

    /// 网页预览截图
    let previewImage: UIImage?

    /// 保留原来的网页控制器和 WKWebView
    let viewController: WebViewController

    /// 加入阅读窗口的时间（用于按最新优先排序）
    let addedAt: Date

    init(
        id: UUID = UUID(),
        websiteURL: String,
        rootURL: String? = nil,
        title: String,
        previewImage: UIImage?,
        viewController: WebViewController,
        addedAt: Date = Date()
    ) {
        self.id = id
        self.websiteURL = websiteURL
        self.rootURL = rootURL ?? websiteURL
        self.title = title
        self.previewImage = previewImage
        self.viewController = viewController
        self.addedAt = addedAt
    }
}

/// 网页阅读窗口卡片 Cell
private final class FloatingWebWindowCollectionViewCell: UICollectionViewCell {
    static let reuseIdentifier = "FloatingWebWindowCollectionViewCell"

    private let cardView = FloatingWebWindowCardView()

    override init(frame: CGRect) {
        super.init(frame: frame)

        cardView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(cardView)

        NSLayoutConstraint.activate([
            cardView.topAnchor.constraint(equalTo: contentView.topAnchor),
            cardView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            cardView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            cardView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// 配置网页卡片
    func configure(
        item: FloatingWebWindowItem,
        onRestore: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        cardView.configure(
            title: item.title,
            previewImage: item.previewImage
        )

        cardView.onRestoreTapped = onRestore
        cardView.onCloseTapped = onClose
    }

    override func prepareForReuse() {
        super.prepareForReuse()

        cardView.onRestoreTapped = nil
        cardView.onCloseTapped = nil
    }
}

/// 阅读窗口管理面板
final class FloatingWebWindowPanelViewController:
    UIViewController,
    UICollectionViewDataSource,
    UICollectionViewDelegateFlowLayout
{
    /// 阅读窗口列表
    private var items: [FloatingWebWindowItem] = []

    /// 收起按钮
    private let collapseButton = UIButton(type: .system)

    /// 页面标题
    private let titleLabel: UILabel = {
        let label = UILabel()
        label.text = "阅读窗口"
        label.textColor = .white
        label.font = .systemFont(ofSize: 18, weight: .semibold)
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()

    /// 空数据提示
    private let emptyStateLabel: UILabel = {
        let label = UILabel()
        label.text = "暂无阅读窗口\n打开任意网址，点击顶部阅读窗口图标即可添加"
        label.textColor = .secondaryLabel
        label.font = .systemFont(ofSize: 14)
        label.textAlignment = .center
        label.numberOfLines = 0
        label.lineBreakMode = .byWordWrapping
        label.translatesAutoresizingMaskIntoConstraints = false
        label.isHidden = true
        return label
    }()

    /// 网格列表
    private let collectionView: UICollectionView

    /// 收起面板回调
    var onCollapseTapped: (() -> Void)?

    /// 恢复网页回调
    var onRestoreWindow: ((FloatingWebWindowItem) -> Void)?

    /// 关闭网页回调
    var onCloseWindow: ((FloatingWebWindowItem) -> Void)?

    /// 记录上一次卡片尺寸
    private var lastItemSize: CGSize = .zero

    /// 导航栏顶部约束
    private var navigationTopConstraint: NSLayoutConstraint!

    override init(nibName nibNameOrNil: String?, bundle nibBundleOrNil: Bundle?) {
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .vertical
        layout.minimumInteritemSpacing = 16
        layout.minimumLineSpacing = 24
        layout.sectionInset = UIEdgeInsets(
            top: 8,
            left: 16,
            bottom: 24,
            right: 16
        )

        collectionView = UICollectionView(
            frame: .zero,
            collectionViewLayout: layout
        )

        super.init(nibName: nibNameOrNil, bundle: nibBundleOrNil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        setupUI()
        setupCollectionView()
        updateEmptyState()
    }

    /// 设置界面
    private func setupUI() {
        view.backgroundColor = UIColor { traitCollection in
            if traitCollection.userInterfaceStyle == .dark {
                return UIColor(
                    red: 38 / 255.0,
                    green: 38 / 255.0,
                    blue: 38 / 255.0,
                    alpha: 1
                )
            } else {
                return UIColor(
                    red: 39 / 255.0,
                    green: 37 / 255.0,
                    blue: 54 / 255.0,
                    alpha: 1
                )
            }
        }

        // MARK: - 右侧返回按钮

        collapseButton.setImage(
            UIImage(
                systemName: "sidebar.left",
                withConfiguration: UIImage.SymbolConfiguration(
                    pointSize: 15,
                    weight: .regular
                )
            ),
            for: .normal
        )
        collapseButton.tintColor = .white
        collapseButton.addTarget(
            self,
            action: #selector(collapseButtonTapped),
            for: .touchUpInside
        )
        collapseButton.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(collapseButton)

        view.addSubview(titleLabel)

        // MARK: - 导航栏布局

        navigationTopConstraint = collapseButton.topAnchor.constraint(
            equalTo: view.topAnchor,
            constant: 60
        )

        NSLayoutConstraint.activate([
            // 导航栏顶部根据状态栏实际高度调整
            navigationTopConstraint,

            // 返回箭头保持在最右侧
            collapseButton.trailingAnchor.constraint(
                equalTo: view.trailingAnchor,
                constant: -16
            ),
            collapseButton.widthAnchor.constraint(equalToConstant: 40),
            collapseButton.heightAnchor.constraint(equalToConstant: 44),
            // 标题位于左侧
            titleLabel.leadingAnchor.constraint(
                equalTo: view.leadingAnchor,
                constant: 16
            ),

            titleLabel.centerYAnchor.constraint(
                equalTo: collapseButton.centerYAnchor
            ),
        ])
    }

    /// 设置网页窗口网格
    private func setupCollectionView() {
        collectionView.backgroundColor = .clear
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.contentInsetAdjustmentBehavior = .never
        collectionView.alwaysBounceVertical = true
        collectionView.translatesAutoresizingMaskIntoConstraints = false

        collectionView.register(
            FloatingWebWindowCollectionViewCell.self,
            forCellWithReuseIdentifier: FloatingWebWindowCollectionViewCell.reuseIdentifier
        )

        view.addSubview(collectionView)
        view.addSubview(emptyStateLabel)

        emptyStateLabel.backgroundColor = .clear
        emptyStateLabel.textColor = UIColor(white: 0.65, alpha: 1.0)
        emptyStateLabel.numberOfLines = 0

        NSLayoutConstraint.activate([
            collectionView.topAnchor.constraint(
                equalTo: collapseButton.bottomAnchor,
                constant: 16
            ),
            collectionView.leadingAnchor.constraint(
                equalTo: view.leadingAnchor
            ),
            collectionView.trailingAnchor.constraint(
                equalTo: view.trailingAnchor
            ),
            collectionView.bottomAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.bottomAnchor
            ),
            emptyStateLabel.centerXAnchor.constraint(
                equalTo: view.centerXAnchor
            ),

            emptyStateLabel.centerYAnchor.constraint(
                equalTo: collectionView.centerYAnchor
            ),

            emptyStateLabel.widthAnchor.constraint(
                equalTo: view.widthAnchor,
                constant: -40
            ),

            emptyStateLabel.heightAnchor.constraint(
                equalToConstant: 60
            ),
        ])
    }

    /// 更新窗口数据
    func setItems(_ newItems: [FloatingWebWindowItem]) {
        items = newItems

        if isViewLoaded {
            collectionView.reloadData()
            updateEmptyState()
        }
    }

    /// 更新空状态
    private func updateEmptyState() {
        let isEmpty = items.isEmpty

        collectionView.isHidden = isEmpty
        emptyStateLabel.isHidden = !isEmpty

        if isEmpty {
            view.bringSubviewToFront(emptyStateLabel)
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()

        // 获取整个 App 窗口的顶部安全区域高度
        let topSafeArea = view.window?.safeAreaInsets.top ?? 0

        // 与系统 44pt 导航栏垂直居中对齐（紧贴顶部安全区域下方）
        navigationTopConstraint.constant = topSafeArea

        // 计算网页卡片尺寸
        guard let layout = collectionView.collectionViewLayout
            as? UICollectionViewFlowLayout
        else {
            return
        }

        let horizontalInsets = layout.sectionInset.left
            + layout.sectionInset.right

        let spacing = layout.minimumInteritemSpacing

        let availableWidth = collectionView.bounds.width
            - horizontalInsets
            - spacing

        let itemWidth = floor(availableWidth / 2)

        guard itemWidth > 0 else {
            return
        }

        let itemHeight = itemWidth * 4.0 / 3.0 + 60

        let newSize = CGSize(
            width: itemWidth,
            height: itemHeight
        )

        guard newSize != lastItemSize else {
            return
        }

        lastItemSize = newSize
        layout.itemSize = newSize
        layout.invalidateLayout()
    }

    // MARK: - UICollectionViewDataSource

    func collectionView(
        _: UICollectionView,
        numberOfItemsInSection _: Int
    ) -> Int {
        items.count
    }

    func collectionView(
        _ collectionView: UICollectionView,
        cellForItemAt indexPath: IndexPath
    ) -> UICollectionViewCell {
        guard let cell = collectionView.dequeueReusableCell(
            withReuseIdentifier: FloatingWebWindowCollectionViewCell.reuseIdentifier,
            for: indexPath
        ) as? FloatingWebWindowCollectionViewCell else {
            return UICollectionViewCell()
        }

        let item = items[indexPath.item]

        cell.configure(
            item: item,
            onRestore: { [weak self] in
                self?.onRestoreWindow?(item)
            },
            onClose: { [weak self] in
                self?.onCloseWindow?(item)
            }
        )

        return cell
    }

    // MARK: - 操作

    /// 收起阅读窗口面板
    @objc private func collapseButtonTapped() {
        onCollapseTapped?()
    }
}
