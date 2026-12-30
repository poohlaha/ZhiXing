import UIKit

/// 通用 GPU 扫光骨架屏（纯 CoreAnimation transform.translation.x，1500ms 匀速循环，自动适配浅色/深色模式）
final class SkeletonShimmerView: UIView {
    struct Block {
        let frame: CGRect
        let cornerRadius: CGFloat
    }

    /// 按当前 bounds 动态生成占位块（支持自适应屏幕宽度）
    var blockProvider: ((CGSize) -> [Block])?

    private let baseLayer = CAShapeLayer()
    private let shimmerLayer = CAGradientLayer()
    private let shimmerMask = CAShapeLayer()
    private var isAnimating = false

    private let shimmerKey = "skeleton.shimmer.translate"

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        clipsToBounds = true

        layer.addSublayer(baseLayer)
        shimmerLayer.startPoint = CGPoint(x: 0, y: 0.5)
        shimmerLayer.endPoint = CGPoint(x: 1, y: 0.5)
        shimmerLayer.locations = [0, 0.42, 0.5, 0.58, 1]
        shimmerLayer.mask = shimmerMask
        layer.addSublayer(shimmerLayer)

        updateColors()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            startShimmer()
        } else {
            stopShimmer()
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            updateColors()
        }
    }

    private func updateColors() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        let base = isDark
            ? UIColor.white.withAlphaComponent(0.07)
            : UIColor.white.withAlphaComponent(0.24)
        let peak = isDark
            ? UIColor.white.withAlphaComponent(0.18)
            : UIColor.white.withAlphaComponent(0.58)
        let mid = isDark
            ? UIColor.white.withAlphaComponent(0.10)
            : UIColor.white.withAlphaComponent(0.22)
        let zeroWhite = UIColor.white.withAlphaComponent(0.0)

        baseLayer.fillColor = base.cgColor
        shimmerLayer.colors = [
            zeroWhite.cgColor,
            mid.cgColor,
            peak.cgColor,
            mid.cgColor,
            zeroWhite.cgColor,
        ]
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 1, bounds.height > 1 else { return }

        let blocks = blockProvider?(bounds.size) ?? []
        let union = UIBezierPath()
        for b in blocks {
            union.append(UIBezierPath(roundedRect: b.frame, cornerRadius: b.cornerRadius))
        }
        baseLayer.frame = bounds
        baseLayer.path = union.cgPath

        shimmerMask.frame = bounds
        shimmerMask.path = union.cgPath

        // 仅动画 GPU transform.translation.x，避免重绘
        let bandWidth = max(bounds.width * 0.55, 160)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        shimmerLayer.frame = CGRect(x: -bandWidth, y: 0, width: bandWidth, height: bounds.height)
        CATransaction.commit()

        if window != nil {
            restartShimmer()
        }
    }

    func startShimmer() {
        guard bounds.width > 1 else { return }
        if !isAnimating {
            restartShimmer()
        }
    }

    func stopShimmer() {
        shimmerLayer.removeAnimation(forKey: shimmerKey)
        isAnimating = false
    }

    private func restartShimmer() {
        shimmerLayer.removeAnimation(forKey: shimmerKey)
        let bandWidth = shimmerLayer.bounds.width
        let distance = bounds.width + bandWidth * 1.4
        let anim = CABasicAnimation(keyPath: "transform.translation.x")
        anim.fromValue = 0
        anim.toValue = distance
        anim.duration = 1.5
        anim.repeatCount = .infinity
        anim.timingFunction = CAMediaTimingFunction(name: .linear)
        anim.isRemovedOnCompletion = false
        shimmerLayer.add(anim, forKey: shimmerKey)
        isAnimating = true
    }
}

// MARK: - 业务预设骨架布局（与真实页面轮廓对齐）

enum SkeletonPresets {
    /// 股票/基金详情页图表区骨架（替代居中转圈）
    static func chartArea(height: CGFloat = 210) -> SkeletonShimmerView {
        let v = SkeletonShimmerView()
        v.translatesAutoresizingMaskIntoConstraints = false
        v.heightAnchor.constraint(equalToConstant: height).isActive = true
        v.blockProvider = { size in
            var blocks: [SkeletonShimmerView.Block] = []
            // 左侧 Y 轴 3 档刻度条
            let ys: [CGFloat] = [20, size.height * 0.44, size.height - 46]
            for y in ys {
                blocks.append(.init(frame: CGRect(x: 0, y: y, width: 42, height: 11), cornerRadius: 4))
            }
            // 主图表区域
            blocks.append(.init(
                frame: CGRect(x: 50, y: 12, width: max(size.width - 54, 40), height: max(size.height - 42, 40)),
                cornerRadius: 10
            ))
            // 底部 3 档时间轴
            let barY = size.height - 18
            blocks.append(.init(frame: CGRect(x: 50, y: barY, width: 42, height: 10), cornerRadius: 4))
            blocks.append(.init(frame: CGRect(x: size.width * 0.5 - 24, y: barY, width: 48, height: 10), cornerRadius: 4))
            blocks.append(.init(frame: CGRect(x: size.width - 48, y: barY, width: 42, height: 10), cornerRadius: 4))
            return blocks
        }
        return v
    }

    /// 商品页首次加载骨架（黄金 3 卡 + 2 组行情列表）
    static func commodityPage() -> UIView {
        let container = UIView()
        container.backgroundColor = .clear

        let card1 = makeCardContainer()
        let goldSkeleton = SkeletonShimmerView()
        goldSkeleton.translatesAutoresizingMaskIntoConstraints = false
        goldSkeleton.heightAnchor.constraint(equalToConstant: 124).isActive = true
        goldSkeleton.blockProvider = { size in
            var blocks: [SkeletonShimmerView.Block] = []
            let gap: CGFloat = 8
            let cardW = (size.width - gap * 2) / 3
            for i in 0 ..< 3 {
                let x = CGFloat(i) * (cardW + gap)
                blocks.append(.init(frame: CGRect(x: x, y: 0, width: cardW, height: 92), cornerRadius: 12))
            }
            blocks.append(.init(frame: CGRect(x: size.width / 2 - 48, y: 104, width: 96, height: 12), cornerRadius: 5))
            return blocks
        }
        card1.addSubview(goldSkeleton)
        pin(goldSkeleton, in: card1, inset: 12)

        let stack = UIStackView(arrangedSubviews: [card1])
        stack.axis = .vertical
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false

        for _ in 0 ..< 2 {
            let head = SkeletonShimmerView()
            head.heightAnchor.constraint(equalToConstant: 24).isActive = true
            head.blockProvider = { size in
                [
                    .init(frame: CGRect(x: 4, y: 5, width: 72, height: 16), cornerRadius: 5),
                    .init(frame: CGRect(x: size.width - 52, y: 6, width: 48, height: 14), cornerRadius: 5),
                ]
            }
            stack.addArrangedSubview(head)
            stack.addArrangedSubview(listCard(rows: 3))
        }

        container.addSubview(stack)
        pin(stack, in: container, inset: 0)
        return container
    }

    /// 通用行情/公告列表卡片骨架
    static func listCard(rows: Int = 4, rowHeight: CGFloat = 62) -> UIView {
        let card = makeCardContainer()
        let sk = SkeletonShimmerView()
        sk.translatesAutoresizingMaskIntoConstraints = false
        let totalH = CGFloat(rows) * rowHeight + 8
        sk.heightAnchor.constraint(equalToConstant: totalH).isActive = true
        sk.blockProvider = { size in
            var blocks: [SkeletonShimmerView.Block] = []
            for i in 0 ..< rows {
                let y = CGFloat(i) * rowHeight + 14
                let titleW = min(size.width * (i.isMultiple(of: 2) ? 0.44 : 0.36), 190)
                blocks.append(.init(frame: CGRect(x: 14, y: y, width: titleW, height: 15), cornerRadius: 5))
                blocks.append(.init(frame: CGRect(x: 14, y: y + 23, width: 92, height: 11), cornerRadius: 4))
                blocks.append(.init(frame: CGRect(x: size.width - 154, y: y + 7, width: 64, height: 16), cornerRadius: 5))
                blocks.append(.init(frame: CGRect(x: size.width - 80, y: y + 3, width: 66, height: 26), cornerRadius: 6))
            }
            return blocks
        }
        card.addSubview(sk)
        pin(sk, in: card, inset: 0)
        return card
    }

    /// 基金排名页骨架（领奖台卡片 + 排行列表卡片）
    static func fundRankingCards() -> [UIView] {
        let podiumCard = makeCardContainer()
        let psk = SkeletonShimmerView()
        psk.translatesAutoresizingMaskIntoConstraints = false
        psk.heightAnchor.constraint(equalToConstant: 162).isActive = true
        psk.blockProvider = { size in
            let pad: CGFloat = 12
            let gap: CGFloat = 10
            let w = max(60, (size.width - pad * 2 - gap * 2) / 3)
            return [
                .init(frame: CGRect(x: pad, y: 34, width: w, height: 112), cornerRadius: 14),
                .init(frame: CGRect(x: pad + w + gap, y: 16, width: w, height: 130), cornerRadius: 14),
                .init(frame: CGRect(x: pad + (w + gap) * 2, y: 34, width: w, height: 112), cornerRadius: 14),
            ]
        }
        podiumCard.addSubview(psk)
        pin(psk, in: podiumCard, inset: 0)
        return [podiumCard, listCard(rows: 6, rowHeight: 56)]
    }

    /// 热门板块页骨架（情绪总览卡 + 双列精选板块 + 列表卡片）
    static func hotSectorsCards() -> [UIView] {
        let overviewCard = makeCardContainer()
        let osk = SkeletonShimmerView()
        osk.translatesAutoresizingMaskIntoConstraints = false
        osk.heightAnchor.constraint(equalToConstant: 96).isActive = true
        osk.blockProvider = { size in
            [
                .init(frame: CGRect(x: 14, y: 14, width: 132, height: 16), cornerRadius: 5),
                .init(frame: CGRect(x: size.width - 134, y: 14, width: 120, height: 18), cornerRadius: 9),
                .init(frame: CGRect(x: 14, y: 44, width: size.width - 28, height: 9), cornerRadius: 4.5),
                .init(frame: CGRect(x: 14, y: 66, width: 118, height: 12), cornerRadius: 4),
            ]
        }
        overviewCard.addSubview(osk)
        pin(osk, in: overviewCard, inset: 0)

        let featWrap = UIView()
        let fsk = SkeletonShimmerView()
        fsk.translatesAutoresizingMaskIntoConstraints = false
        fsk.heightAnchor.constraint(equalToConstant: 122).isActive = true
        fsk.blockProvider = { size in
            let gap: CGFloat = 10
            let w = max(80, (size.width - gap) / 2)
            return [
                .init(frame: CGRect(x: 0, y: 0, width: w, height: 122), cornerRadius: 16),
                .init(frame: CGRect(x: w + gap, y: 0, width: w, height: 122), cornerRadius: 16),
            ]
        }
        featWrap.addSubview(fsk)
        pin(fsk, in: featWrap, inset: 0)

        return [overviewCard, featWrap, listCard(rows: 5, rowHeight: 58)]
    }

    /// 基金动态公告卡片骨架
    static func fundDynamicCards(count: Int = 3) -> [UIView] {
        (0 ..< count).map { idx in
            let card = makeCardContainer()
            let sk = SkeletonShimmerView()
            sk.translatesAutoresizingMaskIntoConstraints = false
            let rows = idx == 0 ? 3 : 2
            sk.heightAnchor.constraint(equalToConstant: CGFloat(34 + rows * 56)).isActive = true
            sk.blockProvider = { size in
                var blocks: [SkeletonShimmerView.Block] = [
                    .init(frame: CGRect(x: 14, y: 12, width: 102, height: 11), cornerRadius: 4),
                ]
                for r in 0 ..< rows {
                    let y = CGFloat(34 + r * 56) + 8
                    let w = size.width - 82 - (r.isMultiple(of: 2) ? 0 : 38)
                    blocks.append(.init(frame: CGRect(x: 14, y: y, width: max(w, 80), height: 14), cornerRadius: 5))
                    blocks.append(.init(frame: CGRect(x: 14, y: y + 22, width: 130, height: 11), cornerRadius: 4))
                    blocks.append(.init(frame: CGRect(x: size.width - 54, y: y + 10, width: 40, height: 11), cornerRadius: 4))
                }
                return blocks
            }
            card.addSubview(sk)
            pin(sk, in: card, inset: 0)
            return card
        }
    }

    /// 股票首页首屏骨架（3 指数卡 + 3×2 板块 + 排行榜）
    static func marketHomePage() -> UIView {
        let wrap = UIView()
        wrap.backgroundColor = .clear

        let sk = SkeletonShimmerView()
        sk.translatesAutoresizingMaskIntoConstraints = false
        sk.blockProvider = { size in
            var blocks: [SkeletonShimmerView.Block] = []
            let pad: CGFloat = 14
            let innerW = size.width - pad * 2
            let gap: CGFloat = 8

            // 顶部 3 指数卡
            let idxW = (innerW - gap * 2) / 3
            for i in 0 ..< 3 {
                blocks.append(.init(frame: CGRect(x: pad + CGFloat(i) * (idxW + gap), y: 10, width: idxW, height: 86), cornerRadius: 12))
            }
            // 市场总览 4 小格
            let oW = (innerW - gap * 3) / 4
            for i in 0 ..< 4 {
                blocks.append(.init(frame: CGRect(x: pad + CGFloat(i) * (oW + gap), y: 110, width: oW, height: 64), cornerRadius: 10))
            }
            // 板块标题 + 3×2 色块
            blocks.append(.init(frame: CGRect(x: pad, y: 192, width: 88, height: 16), cornerRadius: 5))
            let bW = (innerW - gap * 2) / 3
            for row in 0 ..< 2 {
                for col in 0 ..< 3 {
                    blocks.append(.init(
                        frame: CGRect(x: pad + CGFloat(col) * (bW + gap), y: 220 + CGFloat(row) * 74, width: bW, height: 66),
                        cornerRadius: 10
                    ))
                }
            }
            // 排行榜列表行
            blocks.append(.init(frame: CGRect(x: pad, y: 382, width: 104, height: 16), cornerRadius: 5))
            for r in 0 ..< 5 {
                let y = 412 + CGFloat(r) * 60
                blocks.append(.init(frame: CGRect(x: pad, y: y, width: innerW * 0.42, height: 15), cornerRadius: 5))
                blocks.append(.init(frame: CGRect(x: pad, y: y + 22, width: 86, height: 11), cornerRadius: 4))
                blocks.append(.init(frame: size.width - pad - 144 > 0 ? CGRect(x: size.width - pad - 144, y: y + 6, width: 62, height: 16) : .zero, cornerRadius: 5))
                blocks.append(.init(frame: CGRect(x: size.width - pad - 70, y: y + 2, width: 70, height: 26), cornerRadius: 6))
            }
            return blocks
        }
        wrap.addSubview(sk)
        pin(sk, in: wrap, inset: 0)
        return wrap
    }

    private static func makeCardContainer() -> UIView {
        let c = UIView()
        c.backgroundColor = StockDetailUI.translucentCardBg
        c.layer.cornerRadius = 16
        c.clipsToBounds = true
        return c
    }

    private static func pin(_ child: UIView, in parent: UIView, inset: CGFloat) {
        NSLayoutConstraint.activate([
            child.topAnchor.constraint(equalTo: parent.topAnchor, constant: inset),
            child.leadingAnchor.constraint(equalTo: parent.leadingAnchor, constant: inset),
            child.trailingAnchor.constraint(equalTo: parent.trailingAnchor, constant: -inset),
            child.bottomAnchor.constraint(equalTo: parent.bottomAnchor, constant: -inset),
        ])
    }
}
