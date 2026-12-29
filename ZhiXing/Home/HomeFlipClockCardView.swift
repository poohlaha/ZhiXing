import UIKit

/// 首页机械翻页时钟卡片（年月日 · 星期 + 真实 3D 翻页 时:分:秒，对齐参考图）
final class HomeFlipClockCardView: UIView {
    private let bezelView = UIView()
    private let innerRimView = UIView()
    private let dateLabel = UILabel()
    private let hourTile = FlipClockTileView()
    private let minuteTile = FlipClockTileView()
    private let secondTile = FlipClockTileView()

    private var timer: Timer?
    private let dateFmt: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy年MM月dd日"
        return f
    }()

    private let weekFmt: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "EEEE"
        return f
    }()

    private let goldColor = UIColor(red: 0.88, green: 0.70, blue: 0.36, alpha: 1.0)

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
        updateTime(animated: false)
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(refreshGlassBezel),
            name: AppGlassTheme.didChangeNotification,
            object: nil
        )
        refreshGlassBezel()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        stopTicking()
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func refreshGlassBezel() {
        bezelView.layer.borderColor = (AppGlassTheme.isEnabled
            ? UIColor.white.withAlphaComponent(0.24)
            : UIColor.white.withAlphaComponent(0.10)).cgColor
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            updateTime(animated: false)
            startTicking()
        } else {
            stopTicking()
        }
    }

    private func setupUI() {
        backgroundColor = .clear
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.22
        layer.shadowRadius = 10
        layer.shadowOffset = CGSize(width: 0, height: 5)

        bezelView.backgroundColor = UIColor(red: 0.08, green: 0.09, blue: 0.11, alpha: 1.0)
        bezelView.layer.cornerRadius = 18
        bezelView.layer.borderWidth = 1.0
        bezelView.layer.borderColor = UIColor.white.withAlphaComponent(0.10).cgColor
        bezelView.clipsToBounds = true
        bezelView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(bezelView)

        innerRimView.backgroundColor = .clear
        innerRimView.layer.cornerRadius = 14
        innerRimView.layer.borderWidth = 0.8
        innerRimView.layer.borderColor = UIColor.white.withAlphaComponent(0.06).cgColor
        innerRimView.translatesAutoresizingMaskIntoConstraints = false
        bezelView.addSubview(innerRimView)

        dateLabel.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .medium)
        dateLabel.textColor = UIColor(red: 0.80, green: 0.82, blue: 0.88, alpha: 1.0)
        dateLabel.textAlignment = .center
        dateLabel.translatesAutoresizingMaskIntoConstraints = false

        let tilesRow = UIStackView(arrangedSubviews: [
            hourTile,
            makeColonView(),
            minuteTile,
            makeColonView(),
            secondTile,
        ])
        tilesRow.axis = .horizontal
        tilesRow.alignment = .center
        tilesRow.spacing = 6
        tilesRow.translatesAutoresizingMaskIntoConstraints = false

        let contentStack = UIStackView(arrangedSubviews: [dateLabel, tilesRow])
        contentStack.axis = .vertical
        contentStack.alignment = .center
        contentStack.spacing = 10
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        bezelView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            bezelView.topAnchor.constraint(equalTo: topAnchor),
            bezelView.leadingAnchor.constraint(equalTo: leadingAnchor),
            bezelView.trailingAnchor.constraint(equalTo: trailingAnchor),
            bezelView.bottomAnchor.constraint(equalTo: bottomAnchor),

            innerRimView.topAnchor.constraint(equalTo: bezelView.topAnchor, constant: 4),
            innerRimView.leadingAnchor.constraint(equalTo: bezelView.leadingAnchor, constant: 4),
            innerRimView.trailingAnchor.constraint(equalTo: bezelView.trailingAnchor, constant: -4),
            innerRimView.bottomAnchor.constraint(equalTo: bezelView.bottomAnchor, constant: -4),

            contentStack.topAnchor.constraint(equalTo: bezelView.topAnchor, constant: 13),
            contentStack.leadingAnchor.constraint(equalTo: bezelView.leadingAnchor, constant: 14),
            contentStack.trailingAnchor.constraint(equalTo: bezelView.trailingAnchor, constant: -14),
            contentStack.bottomAnchor.constraint(equalTo: bezelView.bottomAnchor, constant: -14),

            hourTile.widthAnchor.constraint(equalTo: minuteTile.widthAnchor),
            minuteTile.widthAnchor.constraint(equalTo: secondTile.widthAnchor),
            hourTile.heightAnchor.constraint(equalToConstant: 70),
            minuteTile.heightAnchor.constraint(equalToConstant: 70),
            secondTile.heightAnchor.constraint(equalToConstant: 70),
            tilesRow.widthAnchor.constraint(equalTo: contentStack.widthAnchor),
        ])

        updateAppearance()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            updateAppearance()
        }
    }

    private func updateAppearance() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        layer.shadowOpacity = isDark ? 0.22 : 0.06
        layer.shadowRadius = isDark ? 10 : 8
        bezelView.backgroundColor = isDark
            ? UIColor(red: 0.08, green: 0.09, blue: 0.11, alpha: 1.0)
            : SettingsStyle.cardBackgroundColor
        bezelView.layer.borderColor = (isDark ? UIColor.white.withAlphaComponent(0.10) : UIColor.black.withAlphaComponent(0.06)).cgColor
        innerRimView.layer.borderColor = (isDark ? UIColor.white.withAlphaComponent(0.06) : UIColor.black.withAlphaComponent(0.04)).cgColor
        updateTime(animated: false)
    }

    private func makeColonView() -> UIView {
        let v = UIView()
        v.translatesAutoresizingMaskIntoConstraints = false
        v.widthAnchor.constraint(equalToConstant: 8).isActive = true
        v.heightAnchor.constraint(equalToConstant: 36).isActive = true

        for cy: CGFloat in [9, 27] {
            let dot = UIView()
            dot.backgroundColor = goldColor
            dot.layer.cornerRadius = 2.5
            dot.layer.shadowColor = goldColor.cgColor
            dot.layer.shadowOpacity = 0.65
            dot.layer.shadowRadius = 2.5
            dot.layer.shadowOffset = .zero
            dot.frame = CGRect(x: 1.5, y: cy - 2.5, width: 5, height: 5)
            v.addSubview(dot)
        }
        return v
    }

    func startTicking() {
        stopTicking()
        let t = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.updateTime(animated: true)
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func stopTicking() {
        timer?.invalidate()
        timer = nil
    }

    private func updateTime(animated: Bool) {
        let now = Date()
        let cal = Calendar.current
        let h = String(format: "%02d", cal.component(.hour, from: now))
        let m = String(format: "%02d", cal.component(.minute, from: now))
        let s = String(format: "%02d", cal.component(.second, from: now))

        let dStr = dateFmt.string(from: now)
        let wStr = weekFmt.string(from: now)
        let isDark = traitCollection.userInterfaceStyle == .dark
        let attr = NSMutableAttributedString(
            string: dStr,
            attributes: [.foregroundColor: isDark ? UIColor(red: 0.86, green: 0.88, blue: 0.92, alpha: 1.0) : UIColor.label]
        )
        attr.append(NSAttributedString(
            string: "  ·  ",
            attributes: [.foregroundColor: goldColor]
        ))
        attr.append(NSAttributedString(
            string: wStr,
            attributes: [.foregroundColor: isDark ? UIColor(red: 0.72, green: 0.75, blue: 0.82, alpha: 1.0) : UIColor.secondaryLabel]
        ))
        dateLabel.attributedText = attr

        hourTile.setValue(h, animated: animated)
        minuteTile.setValue(m, animated: animated)
        secondTile.setValue(s, animated: animated)
    }
}

// MARK: - 单个机械翻页卡片（真实日历式上下半叶 3D 翻页 + 中央缝隙 + 左右黄铜转轴销）

private final class FlipClockTileView: UIView {
    private let cardBg = UIView()
    private let staticTopHalf = FlipHalfView(isTop: true)
    private let staticBottomHalf = FlipHalfView(isTop: false)
    private let creaseLine = UIView()
    private let leftPin = UIView()
    private let rightPin = UIView()

    private var currentValue = ""
    private var activeFlaps: [UIView] = []
    private let goldPinColor = UIColor(red: 0.84, green: 0.65, blue: 0.30, alpha: 1.0)

    override init(frame: CGRect) {
        super.init(frame: frame)

        cardBg.backgroundColor = UIColor(red: 0.08, green: 0.09, blue: 0.12, alpha: 1.0)
        cardBg.layer.cornerRadius = 11
        cardBg.layer.borderWidth = 0.8
        cardBg.layer.borderColor = UIColor.white.withAlphaComponent(0.08).cgColor
        cardBg.clipsToBounds = true
        cardBg.translatesAutoresizingMaskIntoConstraints = false
        addSubview(cardBg)

        cardBg.addSubview(staticTopHalf)
        cardBg.addSubview(staticBottomHalf)

        creaseLine.backgroundColor = UIColor.black.withAlphaComponent(0.85)
        cardBg.addSubview(creaseLine)

        for pin in [leftPin, rightPin] {
            pin.backgroundColor = goldPinColor
            pin.layer.cornerRadius = 1.6
            pin.translatesAutoresizingMaskIntoConstraints = false
            addSubview(pin)
        }

        NSLayoutConstraint.activate([
            cardBg.topAnchor.constraint(equalTo: topAnchor),
            cardBg.leadingAnchor.constraint(equalTo: leadingAnchor),
            cardBg.trailingAnchor.constraint(equalTo: trailingAnchor),
            cardBg.bottomAnchor.constraint(equalTo: bottomAnchor),

            leftPin.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 1.5),
            leftPin.centerYAnchor.constraint(equalTo: centerYAnchor),
            leftPin.widthAnchor.constraint(equalToConstant: 3.2),
            leftPin.heightAnchor.constraint(equalToConstant: 11),

            rightPin.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -1.5),
            rightPin.centerYAnchor.constraint(equalTo: centerYAnchor),
            rightPin.widthAnchor.constraint(equalToConstant: 3.2),
            rightPin.heightAnchor.constraint(equalToConstant: 11),
        ])

        updateTileAppearance()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            updateTileAppearance()
        }
    }

    private func updateTileAppearance() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        cardBg.backgroundColor = isDark
            ? UIColor(red: 0.08, green: 0.09, blue: 0.12, alpha: 1.0)
            : UIColor(red: 0.93, green: 0.94, blue: 0.96, alpha: 1.0)
        cardBg.layer.borderColor = (isDark ? UIColor.white.withAlphaComponent(0.08) : UIColor.black.withAlphaComponent(0.07)).cgColor
        creaseLine.backgroundColor = isDark
            ? UIColor.black.withAlphaComponent(0.85)
            : UIColor.black.withAlphaComponent(0.14)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        let b = cardBg.bounds
        guard b.width > 1, b.height > 1 else { return }
        let midY = b.height / 2
        staticTopHalf.frame = CGRect(x: 0, y: 0, width: b.width, height: midY)
        staticBottomHalf.frame = CGRect(x: 0, y: midY, width: b.width, height: midY)
        creaseLine.frame = CGRect(x: 0, y: midY - 0.9, width: b.width, height: 1.8)
    }

    func setValue(_ value: String, animated: Bool) {
        let oldValue = currentValue
        guard value != oldValue else { return }
        currentValue = value

        // 清理尚未结束的旧翻页叶
        activeFlaps.forEach { $0.removeFromSuperview() }
        activeFlaps.removeAll()

        guard animated, !oldValue.isEmpty, cardBg.bounds.height > 10 else {
            staticTopHalf.setText(value)
            staticBottomHalf.setText(value)
            return
        }

        let b = cardBg.bounds
        let midY = b.height / 2

        // 1. 静态底板：上半显示【新数字】，下半先保留【旧数字】
        staticTopHalf.setText(value)
        staticBottomHalf.setText(oldValue)

        // 2. 顶部翻页叶（显示旧数字上半部，以中线为铰链向下翻至 -90°）
        let oldTopFlap = FlipHalfView(isTop: true)
        oldTopFlap.setText(oldValue)
        oldTopFlap.layer.anchorPoint = CGPoint(x: 0.5, y: 1.0)
        oldTopFlap.frame = CGRect(x: 0, y: 0, width: b.width, height: midY)

        // 3. 底部翻页叶（显示新数字下半部，从 +90° 向下展开至 0°）
        let newBottomFlap = FlipHalfView(isTop: false)
        newBottomFlap.setText(value)
        newBottomFlap.layer.anchorPoint = CGPoint(x: 0.5, y: 0.0)
        newBottomFlap.frame = CGRect(x: 0, y: midY, width: b.width, height: midY)
        newBottomFlap.isHidden = true

        cardBg.insertSubview(oldTopFlap, belowSubview: creaseLine)
        cardBg.insertSubview(newBottomFlap, belowSubview: creaseLine)
        activeFlaps = [oldTopFlap, newBottomFlap]

        var perspective = CATransform3DIdentity
        perspective.m34 = -1.0 / 340.0

        UIView.animate(withDuration: 0.16, delay: 0, options: [.curveEaseIn], animations: {
            oldTopFlap.layer.transform = CATransform3DRotate(perspective, -.pi / 2, 1, 0, 0)
        }) { [weak self, weak oldTopFlap, weak newBottomFlap] finished in
            oldTopFlap?.removeFromSuperview()
            guard finished, let self, let newBottomFlap else {
                newBottomFlap?.removeFromSuperview()
                self?.staticBottomHalf.setText(value)
                return
            }
            newBottomFlap.layer.transform = CATransform3DRotate(perspective, .pi / 2, 1, 0, 0)
            newBottomFlap.isHidden = false
            UIView.animate(withDuration: 0.18, delay: 0, options: [.curveEaseOut], animations: {
                newBottomFlap.layer.transform = CATransform3DIdentity
            }) { [weak self, weak newBottomFlap] _ in
                self?.staticBottomHalf.setText(value)
                newBottomFlap?.removeFromSuperview()
                self?.activeFlaps.removeAll()
            }
        }
    }
}

/// 翻页时钟单个半叶（裁剪完整数字的上半部或下半部，自带金属渐变底色）
private final class FlipHalfView: UIView {
    private let isTop: Bool
    private let grad = CAGradientLayer()
    private let label = UILabel()
    private let digitColor = UIColor(red: 0.96, green: 0.95, blue: 0.92, alpha: 1.0)

    init(isTop: Bool) {
        self.isTop = isTop
        super.init(frame: .zero)
        clipsToBounds = true
        backgroundColor = .clear

        grad.startPoint = CGPoint(x: 0.5, y: 0)
        grad.endPoint = CGPoint(x: 0.5, y: 1)
        layer.addSublayer(grad)

        label.font = .monospacedDigitSystemFont(ofSize: 40, weight: .bold)
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.65
        addSubview(label)

        updateHalfAppearance()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            updateHalfAppearance()
        }
    }

    private func updateHalfAppearance() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        if isDark {
            grad.colors = isTop ? [
                UIColor(red: 0.21, green: 0.22, blue: 0.29, alpha: 1.0).cgColor,
                UIColor(red: 0.13, green: 0.14, blue: 0.19, alpha: 1.0).cgColor,
            ] : [
                UIColor(red: 0.10, green: 0.11, blue: 0.16, alpha: 1.0).cgColor,
                UIColor(red: 0.16, green: 0.17, blue: 0.23, alpha: 1.0).cgColor,
            ]
            label.textColor = digitColor
        } else {
            grad.colors = isTop ? [
                UIColor(red: 0.98, green: 0.985, blue: 0.995, alpha: 1.0).cgColor,
                UIColor(red: 0.92, green: 0.93, blue: 0.955, alpha: 1.0).cgColor,
            ] : [
                UIColor(red: 0.90, green: 0.91, blue: 0.94, alpha: 1.0).cgColor,
                UIColor(red: 0.96, green: 0.97, blue: 0.985, alpha: 1.0).cgColor,
            ]
            label.textColor = UIColor(red: 0.14, green: 0.15, blue: 0.19, alpha: 1.0)
        }
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setText(_ text: String) {
        label.text = text
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        grad.frame = bounds
        let fullH = bounds.height * 2
        // 上半叶显示完整数字的上半，下半叶向上偏移整张高度的一半以精准拼合
        label.frame = CGRect(
            x: 4,
            y: isTop ? 0 : -bounds.height,
            width: max(bounds.width - 8, 10),
            height: fullH
        )
    }
}
