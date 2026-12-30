//
//  FundAlipayOCRImporter.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/29.
//

import Photos
import PhotosUI
import UIKit
import Vision

// MARK: - 支付宝截图本地 OCR 识别数据结构与坐标解析引擎

struct FundAlipayOCRSummary {
    var totalAmount: Double?
    var pendingBuyAmount: Double?
    var yesterdayProfit: Double?
    var holdProfit: Double?
    var cumulativeProfit: Double?

    var recognizedFieldCount: Int {
        [totalAmount, pendingBuyAmount, yesterdayProfit, holdProfit, cumulativeProfit].compactMap { $0 }.count
    }

    var hasAnyValue: Bool { recognizedFieldCount > 0 }
}

struct FundAlipayOCRHoldingDraft {
    let id = UUID()
    var recognizedName: String
    var amount: Double
    var yesterdayProfit: Double?
    var holdProfit: Double
    var holdRate: Double?
    var isAIP: Bool
    var featureBadge: String?
    var isSelected: Bool = true

    var matchedQuote: MarketQuote?
    var matchedBrief: MarketService.FundSearchBrief?
    var isMatching: Bool = true
}

struct FundAlipayOCRBatchResult {
    var summary: FundAlipayOCRSummary
    var holdings: [FundAlipayOCRHoldingDraft]
}

enum FundAlipayOCRParser {
    private struct OCRBox {
        let text: String
        /// 归一化视觉坐标（0 = 顶部/左侧，1 = 底部/右侧）
        let xMin: CGFloat
        let xMax: CGFloat
        let xMid: CGFloat
        let yTop: CGFloat
        let yBottom: CGFloat
        let yMid: CGFloat
        let height: CGFloat
    }

    /// 批量离线识别多张支付宝持仓截图（同时兼容顶部总资产图 1 + 下滑持仓明细列表图，自动去重）
    static func recognize(images: [UIImage], completion: @escaping (FundAlipayOCRBatchResult) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            var mergedSummary = FundAlipayOCRSummary()
            var allDrafts: [FundAlipayOCRHoldingDraft] = []
            var seenNames = Set<String>()

            for img in images {
                let boxes = extractBoxes(from: img)
                guard !boxes.isEmpty else { continue }

                // 1. 识别图 1 顶部总资产 5 项
                let sum = parseTopSummary(from: boxes)
                if mergedSummary.totalAmount == nil, let v = sum.totalAmount { mergedSummary.totalAmount = v }
                if mergedSummary.pendingBuyAmount == nil, let v = sum.pendingBuyAmount { mergedSummary.pendingBuyAmount = v }
                if mergedSummary.yesterdayProfit == nil, let v = sum.yesterdayProfit { mergedSummary.yesterdayProfit = v }
                if mergedSummary.holdProfit == nil, let v = sum.holdProfit { mergedSummary.holdProfit = v }
                if mergedSummary.cumulativeProfit == nil, let v = sum.cumulativeProfit { mergedSummary.cumulativeProfit = v }

                // 2. 识别持仓明细列表（按「名称 + 精确到分的金额」去重，既能去重多张滑屏重叠行，又不会误删同名截断的 A/C/E 不同份额）
                let rows = parseHoldingRows(from: boxes)
                for row in rows {
                    let normName = normalizeFundKey(row.recognizedName)
                    let amtCents = Int(round(row.amount * 100.0))
                    let dedupKey = "\(normName)|\(amtCents)"
                    guard !normName.isEmpty, !seenNames.contains(dedupKey) else { continue }
                    seenNames.insert(dedupKey)
                    allDrafts.append(row)
                }
            }

            DispatchQueue.main.async {
                completion(FundAlipayOCRBatchResult(summary: mergedSummary, holdings: allDrafts))
            }
        }
    }

    /// 检查用户从支付宝切回后最近几分钟内新截的屏（仅当已获相册授权时触发，不主动打扰未授权用户）
    static func fetchRecentScreenshotsSince(_ date: Date, limit: Int = 6, completion: @escaping ([UIImage]) -> Void) {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        guard status == .authorized || status == .limited else {
            completion([])
            return
        }
        DispatchQueue.global(qos: .userInitiated).async {
            let opts = PHFetchOptions()
            opts.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]
            opts.predicate = NSPredicate(
                format: "mediaType == %d AND ((mediaSubtype & %d) != 0) AND creationDate >= %@",
                PHAssetMediaType.image.rawValue,
                PHAssetMediaSubtype.photoScreenshot.rawValue,
                date as NSDate
            )
            let fetched = PHAsset.fetchAssets(with: opts)
            guard fetched.count > 0 else {
                DispatchQueue.main.async { completion([]) }
                return
            }

            let manager = PHImageManager.default()
            let reqOpts = PHImageRequestOptions()
            reqOpts.isSynchronous = true
            reqOpts.deliveryMode = .highQualityFormat
            reqOpts.isNetworkAccessAllowed = true

            var images: [UIImage] = []
            let count = min(fetched.count, limit)
            for i in 0 ..< count {
                let asset = fetched.object(at: i)
                manager.requestImage(
                    for: asset,
                    targetSize: CGSize(width: 1400, height: 3000),
                    contentMode: .aspectFit,
                    options: reqOpts
                ) { img, _ in
                    if let img { images.append(img) }
                }
            }
            DispatchQueue.main.async { completion(images) }
        }
    }

    // MARK: - Apple Vision OCR 提取文字与归一化坐标

    private static func extractBoxes(from image: UIImage) -> [OCRBox] {
        guard let cgImage = normalizedCGImage(image) else { return [] }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["zh-Hans", "en-US"]
        request.usesLanguageCorrection = true

        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return []
        }

        guard let observations = request.results else { return [] }
        return observations.compactMap { obs in
            guard let text = obs.topCandidates(1).first?.string.trimmingCharacters(in: .whitespacesAndNewlines),
                  !text.isEmpty
            else { return nil }
            let r = obs.boundingBox
            let yTop = 1.0 - r.maxY
            let yBottom = 1.0 - r.minY
            return OCRBox(
                text: text,
                xMin: r.minX,
                xMax: r.maxX,
                xMid: r.midX,
                yTop: yTop,
                yBottom: yBottom,
                yMid: (yTop + yBottom) * 0.5,
                height: r.height
            )
        }
    }

    private static func normalizedCGImage(_ image: UIImage) -> CGImage? {
        if image.imageOrientation == .up, let cg = image.cgImage { return cg }
        let renderer = UIGraphicsImageRenderer(size: image.size)
        let flat = renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: image.size)) }
        return flat.cgImage
    }

    // MARK: - 顶部总资产 5 项坐标解析（对齐图 1）

    private static func parseTopSummary(from boxes: [OCRBox]) -> FundAlipayOCRSummary {
        var result = FundAlipayOCRSummary()

        // 1. 总金额(元)
        if let anchor = boxes.first(where: { $0.text.contains("总金额") && $0.yMid < 0.45 }) {
            let candidates = boxes.filter { b in
                b.yMid > anchor.yMid + 0.01 && b.yMid < anchor.yMid + 0.12
                    && abs(b.xMid - anchor.xMid) < 0.30
                    && parseStrictCurrency(b.text) != nil
            }
            if let best = candidates.sorted(by: { $0.height > $1.height }).first,
               let val = parseStrictCurrency(best.text)
            {
                result.totalAmount = val
            }
        }

        // 2. 买入待确认 XXX.XX 元
        if let pendingBox = boxes.first(where: { $0.text.contains("买入待确认") && $0.yMid < 0.50 }) {
            if let v = parseFirstCurrencyInText(pendingBox.text) {
                result.pendingBuyAmount = v
            } else {
                let rightSibling = boxes.first(where: {
                    abs($0.yMid - pendingBox.yMid) < 0.025
                        && $0.xMin >= pendingBox.xMax - 0.02
                        && parseFirstCurrencyInText($0.text) != nil
                })
                if let rightSibling, let v = parseFirstCurrencyInText(rightSibling.text) {
                    result.pendingBuyAmount = v
                }
            }
        }

        // 3. 昨日收益 / 持有收益 / 累计收益（按水平 X 中心就近匹配正下方数字）
        func findValueBelow(keyword: String) -> Double? {
            guard let label = boxes.first(where: {
                $0.text.contains(keyword) && $0.yMid < 0.55 && !$0.text.contains("/")
            }) else { return nil }
            let below = boxes.filter { b in
                b.yMid > label.yMid + 0.01 && b.yMid < label.yMid + 0.09
                    && abs(b.xMid - label.xMid) < 0.16
                    && parseStrictCurrency(b.text) != nil
            }
            guard let best = below.min(by: {
                hypot($0.xMid - label.xMid, ($0.yMid - label.yMid) * 1.6)
                    < hypot($1.xMid - label.xMid, ($1.yMid - label.yMid) * 1.6)
            }) else { return nil }
            return parseStrictCurrency(best.text)
        }

        result.yesterdayProfit = findValueBelow(keyword: "昨日收益")
        result.holdProfit = findValueBelow(keyword: "持有收益")
        result.cumulativeProfit = findValueBelow(keyword: "累计收益")

        return result
    }

    // MARK: - 持仓明细行解析（对齐图 2 / 图 7 / 图 8）

    private static func parseHoldingRows(from boxes: [OCRBox]) -> [FundAlipayOCRHoldingDraft] {
        // 寻找表头「名称 / 金额/昨日收益 / 持有收益/率」作为列表起始 Y 边界
        let headerY: CGFloat = {
            if let h = boxes.first(where: {
                $0.text.contains("金额/昨日收益") || $0.text.contains("持有收益/率") || $0.text == "名称"
            }) {
                return h.yBottom + 0.005
            }
            // 若无表头（长滑截图），跳过顶部导航与总资产区
            if boxes.contains(where: { $0.text.contains("总金额") }) {
                return 0.56
            }
            return 0.12
        }()

        // 动态定位支付宝底部 Tab 栏（基金市场 / 排行 / 自选 / 持有）上沿，避免写死 0.895 把最底行基金的「金选」「定投」标签裁掉
        let footerY: CGFloat = {
            let tabTops = boxes
                .filter { b in
                    let t = b.text.trimmingCharacters(in: .whitespacesAndNewlines)
                    return b.yTop > 0.86 && (t == "基金市场" || t == "排行" || t == "自选" || t == "持有")
                }
                .map(\.yTop)
            if let minTop = tabTops.min() {
                return max(0.88, minTop - 0.008)
            }
            return 0.918
        }()

        let bodyBoxes = boxes.filter { $0.yTop >= headerY && $0.yMid <= footerY }

        // 按中列（金额）与右列（持有收益）定位每条持仓行锚点
        let midNumbers = bodyBoxes
            .filter { $0.xMid >= 0.44 && $0.xMid <= 0.72 && !$0.text.contains("%") }
            .compactMap { box -> (box: OCRBox, value: Double)? in
                guard let val = parseStrictCurrency(box.text), val >= 0 else { return nil }
                // 金额一般不带 +/- 号，昨日收益通常在金额正下方且可能带 +/- 或绝对值较小
                if box.text.hasPrefix("+") || box.text.hasPrefix("-") { return nil }
                return (box, val)
            }
            .sorted { $0.box.yMid < $1.box.yMid }

        // 若同一只基金中列有上下两个无符号数（如 6,938.98 与下方 0.00），仅保留上方作为金额锚点
        var amountAnchors: [(box: OCRBox, amount: Double, yesterday: Double?)] = []
        for cand in midNumbers {
            if let last = amountAnchors.last, abs(cand.box.yMid - last.box.yMid) < 0.042 {
                // 视为上一行的「昨日收益 0.00」
                if amountAnchors[amountAnchors.count - 1].yesterday == nil {
                    amountAnchors[amountAnchors.count - 1].yesterday = cand.value
                }
                continue
            }
            // 查找该金额正下方的昨日收益（可能带 +/-）
            let yest = bodyBoxes.first { b in
                b.xMid >= 0.44 && b.xMid <= 0.72
                    && b.yMid > cand.box.yMid + 0.012 && b.yMid < cand.box.yMid + 0.052
                    && !b.text.contains("%")
                    && parseStrictCurrency(b.text) != nil
            }.flatMap { parseStrictCurrency($0.text) }

            amountAnchors.append((cand.box, cand.value, yest))
        }

        var drafts: [FundAlipayOCRHoldingDraft] = []
        for (anchorIdx, anchor) in amountAnchors.enumerated() {
            let yCenter = anchor.box.yMid
            let prevAnchorY: CGFloat = anchorIdx > 0 ? amountAnchors[anchorIdx - 1].box.yMid : 0
            let nextAnchorY: CGFloat = (anchorIdx + 1 < amountAnchors.count) ? amountAnchors[anchorIdx + 1].box.yMid : 1.0

            // 右列：持有收益（与金额基本同行）+ 持有收益率（含 %，在其下方）
            let profitBox = bodyBoxes.first { b in
                b.xMid > 0.72
                    && abs(b.yMid - yCenter) < 0.028
                    && !b.text.contains("%")
                    && parseStrictCurrency(b.text) != nil
            }
            let rateBox = bodyBoxes.first { b in
                b.xMid > 0.72
                    && b.yMid > yCenter + 0.008 && b.yMid < yCenter + 0.056
                    && b.text.contains("%")
            }

            // 必须同时有右列持有收益或收益率，排除非持仓杂项数字
            guard let holdProfit = profitBox.flatMap({ parseStrictCurrency($0.text) }) else { continue }
            let holdRate = rateBox.flatMap { parsePercent($0.text) }

            // 左列：同一水平带内的基金名称（支持 2 行换行拼接）与「定投」「金选」标签
            let minY = max(yCenter - 0.048, prevAnchorY > 0 ? prevAnchorY + 0.040 : 0)
            let maxY = min(yCenter + 0.095, nextAnchorY < 1.0 ? nextAnchorY - 0.034 : footerY)
            let leftCandidates = bodyBoxes
                .filter { b in
                    b.xMin < 0.46
                        && b.yMid >= minY && b.yMid <= maxY
                        && !isNoiseLeftText(b.text)
                }
                .sorted { $0.yMid < $1.yMid }

            let isAIP = leftCandidates.contains { $0.text.contains("定投") }
            let featureBadge: String? = {
                guard let goldBox = leftCandidates.first(where: { $0.text.contains("金选") }) else { return nil }
                let t = goldBox.text
                if t.contains("指数") { return "金选|指数基金" }
                if t.contains("债") { return "金选|债券基金" }
                if t.contains("股") || t.contains("偏股") { return "金选|偏股基金" }
                if t.contains("稳健") { return "金选|稳健基金" }
                return "金选|精选基金"
            }()
            let namePieces = leftCandidates
                .filter { b in
                    let t = b.text
                    if t == "定投" || t.contains("金选") || t.contains("财富号") { return false }
                    if b.yMid > yCenter + 0.044 { return false }
                    return t.count >= 2
                }
                .prefix(2)
                .map(\.text)

            let joinedName = cleanRecognizedFundName(namePieces.joined())
            guard joinedName.count >= 3 else { continue }

            drafts.append(FundAlipayOCRHoldingDraft(
                recognizedName: joinedName,
                amount: anchor.amount,
                yesterdayProfit: anchor.yesterday,
                holdProfit: holdProfit,
                holdRate: holdRate,
                isAIP: isAIP,
                featureBadge: featureBadge
            ))
        }

        return drafts
    }

    // MARK: - 文本与数字解析工具

    private static func isNoiseLeftText(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // 短词分组胶囊与底栏按钮仅做精确匹配，绝不能用 contains 过滤「指数 / 全球 / 黄金」，否则会误删真实基金名与「金选 指数基金」标签！
        let exactNoise: Set<String> = [
            "全部", "偏股", "偏债", "指数", "黄金", "全球", "名称",
            "持有", "自选", "排行", "基金", "筛选",
        ]
        if exactNoise.contains(trimmed) { return true }
        let containsNoise = [
            "财富号", "进阶类", "稳健类", "主要包含", "基金市场", "我的持有",
            "收益明细", "持仓分析", "交易记录", "买卖计划", "清仓分析", "市场热点",
            "持仓聚焦", "金额/昨日收益", "持有收益/率", "更多产品", "蚂蚁",
        ]
        return containsNoise.contains { trimmed.contains($0) }
    }

    private static func cleanRecognizedFundName(_ raw: String) -> String {
        var s = raw
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "（", with: "(")
            .replacingOccurrences(of: "）", with: ")")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        // 去掉误沾染的「定投」尾部
        if s.hasSuffix("定投") {
            s = String(s.dropLast(2))
        }
        return s
    }

    static func normalizeFundKey(_ name: String) -> String {
        name.lowercased()
            .replacingOccurrences(of: "(", with: "")
            .replacingOccurrences(of: ")", with: "")
            .replacingOccurrences(of: "（", with: "")
            .replacingOccurrences(of: "）", with: "")
            .replacingOccurrences(of: " ", with: "")
    }

    private static func parseStrictCurrency(_ raw: String) -> Double? {
        let cleaned = raw
            .replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: "，", with: "")
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "−", with: "-")
            .replacingOccurrences(of: "—", with: "-")
            .replacingOccurrences(of: "¥", with: "")
            .replacingOccurrences(of: "￥", with: "")
            .replacingOccurrences(of: "元", with: "")
        guard !cleaned.isEmpty,
              cleaned.range(of: #"^[+-]?\d+(\.\d{1,2})?$"#, options: .regularExpression) != nil
        else { return nil }
        return Double(cleaned)
    }

    private static func parseFirstCurrencyInText(_ raw: String) -> Double? {
        let normalized = raw
            .replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: "，", with: "")
            .replacingOccurrences(of: "−", with: "-")
        guard let range = normalized.range(of: #"[+-]?\d+(?:\.\d{1,2})?"#, options: .regularExpression) else {
            return nil
        }
        return Double(normalized[range])
    }

    private static func parsePercent(_ raw: String) -> Double? {
        let cleaned = raw
            .replacingOccurrences(of: "%", with: "")
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "−", with: "-")
        return Double(cleaned)
    }
}

// MARK: - 支付宝截图一键 OCR 导入确认页（总资产 5 项 + 持仓明细全量识别）

final class FundAlipayScreenshotImportViewController: UIViewController, PHPickerViewControllerDelegate {
    private var initialImages: [UIImage]
    private var selectedImageCount = 0

    private var summary = FundAlipayOCRSummary()
    private var drafts: [FundAlipayOCRHoldingDraft] = []
    private var isProcessing = false
    private var hasAutoOpenedPicker = false

    private let scrollView = UIScrollView()
    private let stackView = UIStackView()
    private let summaryCard = UIView()
    private let listCard = UIView()
    private let loadingRow = UIStackView()
    private let spinner = UIActivityIndicatorView(style: .medium)
    private let loadingLabel = UILabel()
    private let confirmButton = UIButton(type: .system)

    init(preloadedImages: [UIImage] = []) {
        initialImages = preloadedImages
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = FundSurfaceTheme.pageBackground
        AppGlassTheme.ensureBackdrop(in: view)

        setupCustomNavigationBar(
            title: "支付宝截图导入",
            showsBackButton: true,
            rightActions: [
                NavigationAction(
                    imageName: "arrow.up.forward.app",
                    accessibilityLabel: "去支付宝",
                    action: { [weak self] in
                        guard let self else { return }
                        FundAlipayJumpHelper.openAlipayFundHoldings(from: self)
                    },
                    pointSize: 15,
                    weight: .medium
                ),
            ]
        )

        setupLayout()
        renderContent()

        if !initialImages.isEmpty {
            runOCR(on: initialImages)
        }

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppearanceChanged),
            name: AppGlassTheme.didChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppearanceChanged),
            name: AppTheme.didChangeNotification,
            object: nil
        )
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if initialImages.isEmpty, !hasAutoOpenedPicker, !summary.hasAnyValue, drafts.isEmpty {
            hasAutoOpenedPicker = true
            presentPhotoPicker()
        }
    }

    @objc private func handleAppearanceChanged() {
        view.backgroundColor = FundSurfaceTheme.pageBackground
        AppGlassTheme.ensureBackdrop(in: view).refreshAppearance()
        summaryCard.zx_refreshGlassSurfaceIfNeeded()
        listCard.zx_refreshGlassSurfaceIfNeeded()
        confirmButton.backgroundColor = AppTheme.primaryColor
        renderContent()
    }

    private func setupLayout() {
        scrollView.alwaysBounceVertical = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        stackView.axis = .vertical
        stackView.spacing = 12
        stackView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stackView)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            stackView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 12),
            stackView.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 14),
            stackView.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -14),
            stackView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -32),
        ])

        // 三步引导条
        let stepsRow = UIStackView(arrangedSubviews: [
            makeStepPill(step: "① 截总览+列表", desc: "顶部图1+下拉列表"),
            makeStepPill(step: "② 批量选图", desc: "多张截屏自动去重"),
            makeStepPill(step: "③ 本地同步", desc: "总资产与单只入库"),
        ])
        stepsRow.axis = .horizontal
        stepsRow.distribution = .fillEqually
        stepsRow.spacing = 8
        stackView.addArrangedSubview(stepsRow)

        // 加载提示行
        spinner.color = AppTheme.primaryColor
        loadingLabel.font = .systemFont(ofSize: 13.5, weight: .medium)
        loadingLabel.textColor = .secondaryLabel
        loadingRow.axis = .horizontal
        loadingRow.alignment = .center
        loadingRow.spacing = 8
        loadingRow.addArrangedSubview(UIView())
        loadingRow.addArrangedSubview(spinner)
        loadingRow.addArrangedSubview(loadingLabel)
        loadingRow.addArrangedSubview(UIView())
        loadingRow.isHidden = true
        stackView.addArrangedSubview(loadingRow)

        configureGlassCard(summaryCard)
        configureGlassCard(listCard)
        stackView.addArrangedSubview(summaryCard)
        stackView.addArrangedSubview(listCard)

        let privacyNote = UILabel()
        privacyNote.text = "🔒 全程使用 iOS 原生 Apple Vision 本地识别，截屏不上传任何服务器；点击任意识别项可微调数值或重新选择对应基金。"
        privacyNote.font = .systemFont(ofSize: 11.5)
        privacyNote.textColor = .tertiaryLabel
        privacyNote.numberOfLines = 0
        stackView.addArrangedSubview(privacyNote)

        confirmButton.setTitleColor(.white, for: .normal)
        confirmButton.titleLabel?.font = .systemFont(ofSize: 15.5, weight: .bold)
        confirmButton.backgroundColor = AppTheme.primaryColor
        confirmButton.layer.cornerRadius = 24
        confirmButton.layer.cornerCurve = .continuous
        confirmButton.heightAnchor.constraint(equalToConstant: 48).isActive = true
        confirmButton.addTarget(self, action: #selector(confirmImportTapped), for: .touchUpInside)
        stackView.addArrangedSubview(confirmButton)
    }

    private func configureGlassCard(_ card: UIView) {
        card.layer.cornerRadius = 16
        card.layer.cornerCurve = .continuous
        card.clipsToBounds = true
        card.zx_configureGlassSurface(
            cornerRadius: 16,
            level: .regular,
            solidBackground: FundSurfaceTheme.cardBackground,
            showsShadow: false
        )
    }

    private func makeStepPill(step: String, desc: String) -> UIView {
        let box = UIView()
        box.layer.cornerRadius = 12
        box.layer.cornerCurve = .continuous
        box.clipsToBounds = true
        box.zx_configureGlassSurface(
            cornerRadius: 12,
            level: .regular,
            solidBackground: FundSurfaceTheme.cardBackground,
            showsShadow: false
        )
        let t = UILabel()
        t.text = step
        t.font = .systemFont(ofSize: 12, weight: .bold)
        t.textColor = AppTheme.primaryColor
        t.textAlignment = .center

        let d = UILabel()
        d.text = desc
        d.font = .systemFont(ofSize: 11)
        d.textColor = .secondaryLabel
        d.textAlignment = .center

        let col = UIStackView(arrangedSubviews: [t, d])
        col.axis = .vertical
        col.spacing = 3
        col.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(col)
        NSLayoutConstraint.activate([
            col.topAnchor.constraint(equalTo: box.topAnchor, constant: 10),
            col.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -10),
            col.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 6),
            col.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -6),
        ])
        return box
    }

    // MARK: - 相册多选 & 执行本地 OCR

    @objc private func presentPhotoPicker() {
        var cfg = PHPickerConfiguration(photoLibrary: .shared())
        cfg.filter = .images
        cfg.selectionLimit = 10
        let picker = PHPickerViewController(configuration: cfg)
        picker.delegate = self
        present(picker, animated: true)
    }

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        guard !results.isEmpty else { return }

        isProcessing = true
        loadingLabel.text = "正在读取 \(results.count) 张截图并本地识别..."
        spinner.startAnimating()
        loadingRow.isHidden = false
        renderContent()

        let group = DispatchGroup()
        let lock = NSLock()
        var loaded: [(Int, UIImage)] = []

        for (idx, r) in results.enumerated() where r.itemProvider.canLoadObject(ofClass: UIImage.self) {
            group.enter()
            r.itemProvider.loadObject(ofClass: UIImage.self) { obj, _ in
                defer { group.leave() }
                if let img = obj as? UIImage {
                    lock.lock()
                    loaded.append((idx, img))
                    lock.unlock()
                }
            }
        }

        group.notify(queue: .main) { [weak self] in
            let ordered = loaded.sorted { $0.0 < $1.0 }.map(\.1)
            self?.runOCR(on: ordered)
        }
    }

    private func runOCR(on images: [UIImage]) {
        selectedImageCount = images.count
        isProcessing = true
        loadingLabel.text = "Apple Vision 正在本地识别 \(images.count) 张截图..."
        spinner.startAnimating()
        loadingRow.isHidden = false
        renderContent()

        FundAlipayOCRParser.recognize(images: images) { [weak self] result in
            guard let self else { return }
            self.summary = result.summary
            self.drafts = result.holdings
            self.isProcessing = false
            self.spinner.stopAnimating()
            self.loadingRow.isHidden = true
            self.renderContent()
            self.resolveMatchedFundsForDrafts()
        }
    }

    private func resolveMatchedFundsForDrafts() {
        let localKnown = MarketStore.shared.watchlist + MarketService.shared.hotFundsCatalog
        for idx in drafts.indices {
            let draftId = drafts[idx].id
            let targetName = drafts[idx].recognizedName
            let normTarget = FundAlipayOCRParser.normalizeFundKey(targetName)

            // 1. 先匹配本地自选/热门基金（剥离后缀 A/C/E/D/T、人民币、QDII 等提取核心基金名做对齐，
            //    避免 "摩根标普500指数(QDII)A" 漏掉 "摩根标普500指数(QDII)人民币A (017641)" 而误中 "017643"）
            let extractBaseKey: (String) -> String = { raw in
                var s = FundAlipayOCRParser.normalizeFundKey(raw)
                for token in ["qdii", "lof", "fof", "etf", "人民币", "美元", "美钞", "美汇", "现汇", "现钞", "...", "…"] {
                    s = s.replacingOccurrences(of: token, with: "")
                }
                while let last = s.last, last == "a" || last == "c" || last == "e" || last == "d" || last == "t" {
                    s.removeLast()
                }
                return s
            }
            let targetBase = extractBaseKey(targetName)
            if targetBase.count >= 4 {
                let localHits = localKnown.filter { q in
                    let n = FundAlipayOCRParser.normalizeFundKey(q.name)
                    let qBase = extractBaseKey(q.name)
                    return n == normTarget
                        || qBase == targetBase
                        || (targetBase.count >= 5 && qBase.contains(targetBase))
                        || (qBase.count >= 5 && targetBase.contains(qBase))
                }
                let usedIds = Set(drafts.compactMap { $0.id == draftId ? nil : $0.matchedQuote?.id })
                // 若截图中明确带份额后缀（如 A/C/E/D），本地自选必须精确命中该份额，否则落到联网搜索，避免把 017643 误当成 A 份额 017641
                if let bestLocal = pickBestQuote(
                    from: localHits,
                    targetName: targetName,
                    excludingIds: usedIds,
                    allowDuplicateFallback: false,
                    requireExactShareClass: true
                ) {
                    applyMatchedQuote(bestLocal, forDraftId: draftId)
                    continue
                }
            }

            // 2. 联网模糊匹配天天基金真实 6 位代码（少于 2 个有效字符绝不瞎搜，避免把残缺的 "(QDII)D" 搜成 "德邦短债D"）
            let query = buildSearchKeyword(from: targetName)
            guard query.count >= 2 else {
                markDraftUnmatched(draftId: draftId)
                continue
            }
            MarketService.shared.searchFunds(keyword: query) { [weak self] items in
                guard let self else { return }
                let usedIds = Set(self.drafts.compactMap { $0.id == draftId ? nil : $0.matchedQuote?.id })
                if let best = self.pickBestQuote(from: items, targetName: targetName, excludingIds: usedIds, allowDuplicateFallback: false) {
                    self.applyMatchedQuote(best, forDraftId: draftId)
                } else {
                    // 兜底：截取前 6 个汉字再查一次
                    let shorter = String(query.prefix(6))
                    if shorter.count >= 3, shorter != query {
                        MarketService.shared.searchFunds(keyword: shorter) { [weak self] items2 in
                            guard let self else { return }
                            let usedIds2 = Set(self.drafts.compactMap { $0.id == draftId ? nil : $0.matchedQuote?.id })
                            if let best2 = self.pickBestQuote(from: items2, targetName: targetName, excludingIds: usedIds2, allowDuplicateFallback: true) {
                                self.applyMatchedQuote(best2, forDraftId: draftId)
                            } else if let fallback = self.pickBestQuote(from: items, targetName: targetName, excludingIds: usedIds2, allowDuplicateFallback: true) {
                                self.applyMatchedQuote(fallback, forDraftId: draftId)
                            } else {
                                self.markDraftUnmatched(draftId: draftId)
                            }
                        }
                    } else if let fallback = self.pickBestQuote(from: items, targetName: targetName, excludingIds: usedIds, allowDuplicateFallback: true) {
                        self.applyMatchedQuote(fallback, forDraftId: draftId)
                    } else {
                        self.markDraftUnmatched(draftId: draftId)
                    }
                }
            }
        }
    }

    private func buildSearchKeyword(from name: String) -> String {
        var s = name
            .replacingOccurrences(of: "(QDII)", with: "")
            .replacingOccurrences(of: "(LOF)", with: "")
            .replacingOccurrences(of: "(FOF)", with: "")
            .replacingOccurrences(of: "...", with: "")
            .replacingOccurrences(of: "…", with: "")
            .replacingOccurrences(of: "标准普尔", with: "标普")
            .replacingOccurrences(of: "美国", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if s.count > 12 { s = String(s.prefix(12)) }
        return s
    }

    private func pickBestQuote(
        from items: [MarketQuote],
        targetName: String,
        excludingIds: Set<String> = [],
        allowDuplicateFallback: Bool = true,
        requireExactShareClass: Bool = false
    ) -> MarketQuote? {
        guard !items.isEmpty else { return nil }
        // 若截图中未明确写「美元 / 美钞 / 美汇」，优先过滤掉美元/美钞/美汇份额，避免把人民币基金误匹配成美元份额（如 017643 摩根标普500美汇 vs 017641 人民币A）
        let isUSDName: (String) -> Bool = { n in
            n.contains("美元") || n.contains("美钞") || n.contains("美汇") || n.uppercased().contains("USD")
        }
        let wantsUSD = isUSDName(targetName)
        let currencyPool: [MarketQuote] = {
            if wantsUSD {
                let usd = items.filter { isUSDName($0.name) }
                return usd.isEmpty ? items : usd
            }
            let rmb = items.filter { !isUSDName($0.name) }
            return rmb.isEmpty ? items : rmb
        }()

        // 支付宝持仓列表中同一只基金代码只会合并为 1 条，不同行必然是不同代码（如 A / C / E / T 份额）
        let candidatePool: [MarketQuote] = {
            guard !excludingIds.isEmpty else { return currencyPool }
            let unused = currencyPool.filter { !excludingIds.contains($0.id) }
            if !unused.isEmpty { return unused }
            return allowDuplicateFallback ? currencyPool : []
        }()
        guard !candidatePool.isEmpty else { return nil }

        let shareClass: Character? = {
            if let last = targetName.last, last == "A" || last == "C" || last == "E" || last == "D" || last == "T" { return last }
            return nil
        }()
        if let sc = shareClass {
            let s = String(sc)
            let matchesClass: (MarketQuote) -> Bool = {
                $0.name.hasSuffix(s) || $0.name.contains(")\(s)") || $0.name.contains("人民币\(s)") || $0.name.contains("\(s)人民币")
            }
            // 优先同时命中「人民币 + 目标份额」（如 017641 摩根标普500指数(QDII)人民币A），再回退普通份额匹配
            if !wantsUSD, let exactRMB = candidatePool.first(where: { $0.name.contains("人民币") && matchesClass($0) }) {
                return exactRMB
            }
            if let exactClass = candidatePool.first(where: matchesClass) {
                return exactClass
            }
            if requireExactShareClass {
                return nil
            }
        }

        // 未显式带份额后缀（如被支付宝截断成 ...）时，按常见持有顺序 A → C → E → T 顺延匹配人民币份额
        if !wantsUSD {
            let rmbCandidates = candidatePool.filter { $0.name.contains("人民币") }
            let pool = rmbCandidates.isEmpty ? candidatePool : rmbCandidates
            let preferredOrder: [String] = ["A", "C", "E", "T", "D"]
            for sc in preferredOrder {
                if let hit = pool.first(where: { $0.name.hasSuffix(sc) || $0.name.contains(")\(sc)") || $0.name.contains("\(sc)人民币") }) {
                    return hit
                }
            }
            return pool.first
        }
        return candidatePool.first
    }

    private func applyMatchedQuote(_ quote: MarketQuote, forDraftId id: UUID) {
        guard let idx = drafts.firstIndex(where: { $0.id == id }) else { return }
        drafts[idx].matchedQuote = quote
        drafts[idx].isMatching = false
        renderContent()

        MarketService.shared.fetchFundSearchBriefs(codes: [quote.code], maxCount: 1) { [weak self] map in
            guard let self, let b = map[quote.code],
                  let curIdx = self.drafts.firstIndex(where: { $0.id == id })
            else { return }
            self.drafts[curIdx].matchedBrief = b
            self.renderContent()
        }
    }

    private func markDraftUnmatched(draftId: UUID) {
        guard let idx = drafts.firstIndex(where: { $0.id == draftId }) else { return }
        drafts[idx].isMatching = false
        renderContent()
    }

    // MARK: - 渲染识别结果

    private func renderContent() {
        renderSummaryCard()
        renderListCard()

        let selectedValid = drafts.filter { $0.isSelected && $0.matchedQuote != nil }.count
        let hasSummary = summary.hasAnyValue
        if !hasSummary && drafts.isEmpty {
            confirmButton.setTitle("从相册选择支付宝持仓截图", for: .normal)
            confirmButton.alpha = 1
        } else {
            let parts: [String] = [
                hasSummary ? "总资产" : nil,
                selectedValid > 0 ? "\(selectedValid) 只持仓" : nil,
            ].compactMap { $0 }
            let suffix = parts.isEmpty ? "请先选择截图" : "确认同步" + parts.joined(separator: " + ")
            confirmButton.setTitle(suffix, for: .normal)
            confirmButton.alpha = parts.isEmpty ? 0.55 : 1.0
        }
    }

    private func renderSummaryCard() {
        summaryCard.subviews.filter { !($0 is AppGlassBackingView) }.forEach { $0.removeFromSuperview() }
        summaryCard.isHidden = !summary.hasAnyValue
        guard summary.hasAnyValue else { return }

        let dot = UIView()
        dot.backgroundColor = AppTheme.primaryColor
        dot.layer.cornerRadius = 3.5
        dot.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([dot.widthAnchor.constraint(equalToConstant: 7), dot.heightAnchor.constraint(equalToConstant: 7)])

        let headLbl = UILabel()
        headLbl.text = "已识别顶部总资产（点击可微调）"
        headLbl.font = .systemFont(ofSize: 13.5, weight: .bold)
        headLbl.textColor = .label

        let pill = UILabel()
        pill.text = "  \(summary.recognizedFieldCount) 项命中  "
        pill.font = .systemFont(ofSize: 11, weight: .semibold)
        pill.textColor = AppTheme.primaryColor
        pill.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.12)
        pill.layer.cornerRadius = 9
        pill.clipsToBounds = true
        pill.heightAnchor.constraint(equalToConstant: 19).isActive = true

        let headRow = UIStackView(arrangedSubviews: [dot, headLbl, UIView(), pill])
        headRow.axis = .horizontal
        headRow.alignment = .center
        headRow.spacing = 6

        // 总金额 + 买入待确认
        let totalCap = UILabel()
        totalCap.text = "总金额(元)"
        totalCap.font = .systemFont(ofSize: 11)
        totalCap.textColor = .tertiaryLabel
        let totalVal = UILabel()
        totalVal.text = summary.totalAmount.map { formatCurrency($0, signed: false) } ?? "--"
        totalVal.font = .monospacedDigitSystemFont(ofSize: 22, weight: .heavy)
        totalVal.textColor = .label

        let totalCol = UIStackView(arrangedSubviews: [totalCap, totalVal])
        totalCol.axis = .vertical; totalCol.spacing = 2

        let pendCap = UILabel()
        pendCap.text = "买入待确认"
        pendCap.font = .systemFont(ofSize: 11)
        pendCap.textColor = .tertiaryLabel
        pendCap.textAlignment = .right
        let pendVal = UILabel()
        pendVal.text = summary.pendingBuyAmount.map { "\(formatCurrency($0, signed: false)) 元" } ?? "0.00 元"
        pendVal.font = .monospacedDigitSystemFont(ofSize: 14.5, weight: .bold)
        pendVal.textColor = AppTheme.primaryColor
        pendVal.textAlignment = .right

        let pendCol = UIStackView(arrangedSubviews: [pendCap, pendVal])
        pendCol.axis = .vertical; pendCol.spacing = 2

        let topNumRow = UIStackView(arrangedSubviews: [totalCol, UIView(), pendCol])
        topNumRow.axis = .horizontal
        topNumRow.alignment = .bottom

        let sep = UIView()
        sep.backgroundColor = FundSurfaceTheme.divider
        sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale).isActive = true

        let metricsRow = UIStackView(arrangedSubviews: [
            makeSummaryCell(title: "昨日收益(元)", value: summary.yesterdayProfit),
            makeSummaryCell(title: "持有收益(元)", value: summary.holdProfit),
            makeSummaryCell(title: "累计收益(元)", value: summary.cumulativeProfit),
        ])
        metricsRow.axis = .horizontal
        metricsRow.distribution = .fillEqually
        metricsRow.spacing = 8

        let tapBtn = UIControl()
        tapBtn.translatesAutoresizingMaskIntoConstraints = false
        tapBtn.addAction(UIAction { [weak self] _ in
            self?.promptEditSummary()
        }, for: .touchUpInside)

        let col = UIStackView(arrangedSubviews: [headRow, topNumRow, sep, metricsRow])
        col.axis = .vertical
        col.spacing = 11
        col.isUserInteractionEnabled = false
        col.translatesAutoresizingMaskIntoConstraints = false

        tapBtn.addSubview(col)
        summaryCard.addSubview(tapBtn)
        NSLayoutConstraint.activate([
            tapBtn.topAnchor.constraint(equalTo: summaryCard.topAnchor),
            tapBtn.leadingAnchor.constraint(equalTo: summaryCard.leadingAnchor),
            tapBtn.trailingAnchor.constraint(equalTo: summaryCard.trailingAnchor),
            tapBtn.bottomAnchor.constraint(equalTo: summaryCard.bottomAnchor),

            col.topAnchor.constraint(equalTo: tapBtn.topAnchor, constant: 14),
            col.bottomAnchor.constraint(equalTo: tapBtn.bottomAnchor, constant: -14),
            col.leadingAnchor.constraint(equalTo: tapBtn.leadingAnchor, constant: 14),
            col.trailingAnchor.constraint(equalTo: tapBtn.trailingAnchor, constant: -14),
        ])
    }

    private func makeSummaryCell(title: String, value: Double?) -> UIView {
        let cap = UILabel()
        cap.text = title
        cap.font = .systemFont(ofSize: 11)
        cap.textColor = .tertiaryLabel
        let val = UILabel()
        val.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .bold)
        if let v = value {
            val.text = formatCurrency(v, signed: true)
            val.textColor = FundSurfaceTheme.changeColor(for: v)
        } else {
            val.text = "--"
            val.textColor = .tertiaryLabel
        }
        let col = UIStackView(arrangedSubviews: [cap, val])
        col.axis = .vertical
        col.spacing = 3
        return col
    }

    private func renderListCard() {
        listCard.subviews.filter { !($0 is AppGlassBackingView) }.forEach { $0.removeFromSuperview() }

        let col = UIStackView()
        col.axis = .vertical
        col.spacing = 0
        col.translatesAutoresizingMaskIntoConstraints = false
        listCard.addSubview(col)
        NSLayoutConstraint.activate([
            col.topAnchor.constraint(equalTo: listCard.topAnchor, constant: 12),
            col.bottomAnchor.constraint(equalTo: listCard.bottomAnchor, constant: -12),
            col.leadingAnchor.constraint(equalTo: listCard.leadingAnchor, constant: 14),
            col.trailingAnchor.constraint(equalTo: listCard.trailingAnchor, constant: -14),
        ])

        let headTitle = UILabel()
        headTitle.text = drafts.isEmpty
            ? (selectedImageCount > 0 ? "未检测到单只持仓列表" : "待选择支付宝持仓截图")
            : "已识别持仓明细（\(drafts.count) 只 · 自动去重）"
        headTitle.font = .systemFont(ofSize: 13.5, weight: .bold)
        headTitle.textColor = .label

        let repickBtn = UIButton(type: .system)
        repickBtn.setTitle(selectedImageCount > 0 ? "重新选图" : "选择截图", for: .normal)
        repickBtn.titleLabel?.font = .systemFont(ofSize: 12, weight: .semibold)
        repickBtn.setTitleColor(AppTheme.primaryColor, for: .normal)
        repickBtn.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.12)
        repickBtn.layer.cornerRadius = 8
        repickBtn.applyContentInsets(UIEdgeInsets(top: 4, left: 10, bottom: 4, right: 10))
        repickBtn.addTarget(self, action: #selector(presentPhotoPicker), for: .touchUpInside)

        let headRow = UIStackView(arrangedSubviews: [headTitle, UIView(), repickBtn])
        headRow.axis = .horizontal
        headRow.alignment = .center
        col.addArrangedSubview(headRow)
        col.setCustomSpacing(10, after: headRow)

        if drafts.isEmpty {
            let hint = UILabel()
            hint.text = selectedImageCount > 0
                ? (summary.hasAnyValue ? "当前截屏包含顶部总资产，可再补选向下滑动后的持仓列表截图，或直接确认同步总资产。" : "请截取清晰的支付宝「基金 → 持有」页面截图，确保基金名称、金额与持有收益完整可见。")
                : "点击右上角图标可先去支付宝截屏，回来点击「选择截图」支持一次多选。"
            hint.font = .systemFont(ofSize: 12.5)
            hint.textColor = .secondaryLabel
            hint.numberOfLines = 0
            col.addArrangedSubview(hint)
            return
        }

        for (idx, item) in drafts.enumerated() {
            if idx > 0 {
                let sep = UIView()
                sep.backgroundColor = FundSurfaceTheme.divider
                sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale).isActive = true
                col.addArrangedSubview(sep)
            }
            col.addArrangedSubview(makeDraftRow(item, index: idx))
        }
    }

    private func makeDraftRow(_ item: FundAlipayOCRHoldingDraft, index: Int) -> UIView {
        let row = UIView()

        let checkBtn = UIButton(type: .system)
        let imgName = item.isSelected ? "checkmark.square.fill" : "square"
        checkBtn.setImage(
            UIImage(systemName: imgName, withConfiguration: UIImage.SymbolConfiguration(pointSize: 19, weight: .semibold)),
            for: .normal
        )
        checkBtn.tintColor = item.isSelected ? AppTheme.primaryColor : .tertiaryLabel
        checkBtn.translatesAutoresizingMaskIntoConstraints = false
        checkBtn.addAction(UIAction { [weak self] _ in
            guard let self, self.drafts.indices.contains(index) else { return }
            self.drafts[index].isSelected.toggle()
            self.renderContent()
        }, for: .touchUpInside)

        let contentTap = UIControl()
        contentTap.translatesAutoresizingMaskIntoConstraints = false

        let nameLbl = UILabel()
        nameLbl.text = item.matchedQuote?.name ?? item.recognizedName
        nameLbl.font = .systemFont(ofSize: 13.5, weight: .semibold)
        nameLbl.textColor = .label
        nameLbl.numberOfLines = 0
        nameLbl.lineBreakMode = .byCharWrapping
        nameLbl.setContentHuggingPriority(.defaultLow, for: .horizontal)
        nameLbl.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let subLbl = UILabel()
        subLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
        subLbl.numberOfLines = 0
        subLbl.setContentHuggingPriority(.defaultLow, for: .horizontal)
        subLbl.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        if let q = item.matchedQuote {
            let isDupCode = item.isSelected && drafts.prefix(index).contains {
                $0.isSelected && $0.matchedQuote?.id == q.id
            }
            if isDupCode {
                subLbl.text = "与上方代码 \(q.code) 重复，点此重选 A/C 份额 ›"
                subLbl.textColor = .systemOrange
            } else {
                let navStr = item.matchedBrief.map { String(format: " · 净值 %.4f", $0.nav) } ?? ""
                let badgeStr = item.featureBadge.map { " · \($0.replacingOccurrences(of: "|", with: " "))" } ?? ""
                let aipStr = item.isAIP ? " · 定投" : ""
                subLbl.text = "已匹配 \(q.code)\(navStr)\(badgeStr)\(aipStr)"
                subLbl.textColor = .secondaryLabel
            }
        } else if item.isMatching {
            subLbl.text = "正在自动匹配基金代码..."
            subLbl.textColor = AppTheme.primaryColor
        } else {
            subLbl.text = "未自动匹配，点此手动选基 ›"
            subLbl.textColor = .systemOrange
        }

        let leftCol = UIStackView(arrangedSubviews: [nameLbl, subLbl])
        leftCol.axis = .vertical
        leftCol.spacing = 3
        leftCol.setContentHuggingPriority(.defaultLow, for: .horizontal)
        leftCol.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        leftCol.isUserInteractionEnabled = false
        leftCol.translatesAutoresizingMaskIntoConstraints = false

        let amtLbl = UILabel()
        amtLbl.text = formatCurrency(item.amount, signed: false)
        amtLbl.font = .monospacedDigitSystemFont(ofSize: 14, weight: .bold)
        amtLbl.textColor = .label
        amtLbl.textAlignment = .right
        amtLbl.lineBreakMode = .byClipping
        amtLbl.adjustsFontSizeToFitWidth = true
        amtLbl.minimumScaleFactor = 0.82
        amtLbl.setContentHuggingPriority(.required, for: .horizontal)
        amtLbl.setContentCompressionResistancePriority(.required, for: .horizontal)

        let profLbl = UILabel()
        profLbl.text = formatCurrency(item.holdProfit, signed: true)
        profLbl.font = .monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        profLbl.textColor = FundSurfaceTheme.changeColor(for: item.holdProfit)
        profLbl.textAlignment = .right
        profLbl.lineBreakMode = .byClipping
        profLbl.adjustsFontSizeToFitWidth = true
        profLbl.minimumScaleFactor = 0.82
        profLbl.setContentHuggingPriority(.required, for: .horizontal)
        profLbl.setContentCompressionResistancePriority(.required, for: .horizontal)

        let rightCol = UIStackView(arrangedSubviews: [amtLbl, profLbl])
        rightCol.axis = .vertical
        rightCol.spacing = 2
        rightCol.setContentHuggingPriority(.required, for: .horizontal)
        rightCol.setContentCompressionResistancePriority(.required, for: .horizontal)
        rightCol.isUserInteractionEnabled = false
        rightCol.translatesAutoresizingMaskIntoConstraints = false

        contentTap.addSubview(leftCol)
        contentTap.addSubview(rightCol)

        contentTap.addAction(UIAction { [weak self] _ in
            self?.promptEditDraft(at: index)
        }, for: .touchUpInside)

        row.addSubview(checkBtn)
        row.addSubview(contentTap)
        NSLayoutConstraint.activate([
            checkBtn.leadingAnchor.constraint(equalTo: row.leadingAnchor),
            checkBtn.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            checkBtn.widthAnchor.constraint(equalToConstant: 28),
            checkBtn.heightAnchor.constraint(equalToConstant: 28),

            contentTap.leadingAnchor.constraint(equalTo: checkBtn.trailingAnchor, constant: 6),
            contentTap.trailingAnchor.constraint(equalTo: row.trailingAnchor),
            contentTap.topAnchor.constraint(equalTo: row.topAnchor),
            contentTap.bottomAnchor.constraint(equalTo: row.bottomAnchor),

            rightCol.trailingAnchor.constraint(equalTo: contentTap.trailingAnchor),
            rightCol.centerYAnchor.constraint(equalTo: contentTap.centerYAnchor),
            rightCol.widthAnchor.constraint(greaterThanOrEqualToConstant: 84),

            leftCol.leadingAnchor.constraint(equalTo: contentTap.leadingAnchor),
            leftCol.trailingAnchor.constraint(equalTo: rightCol.leadingAnchor, constant: -10),
            leftCol.topAnchor.constraint(equalTo: contentTap.topAnchor, constant: 11),
            leftCol.bottomAnchor.constraint(equalTo: contentTap.bottomAnchor, constant: -11),
        ])
        return row
    }

    // MARK: - 微调识别项与确认同步

    private func promptEditSummary() {
        let sheet = FundAlipaySummaryEditSheetController(summary: summary) { [weak self] updated in
            guard let self else { return }
            self.summary = updated
            self.renderContent()
        }
        present(sheet, animated: false)
    }

    private func promptEditDraft(at index: Int) {
        guard drafts.indices.contains(index) else { return }
        let draft = drafts[index]
        let sheet = FundAlipayDraftEditSheetController(
            draft: draft,
            onSave: { [weak self] newAmount, newProfit in
                guard let self, self.drafts.indices.contains(index) else { return }
                if newAmount > 0 { self.drafts[index].amount = newAmount }
                self.drafts[index].holdProfit = newProfit
                self.renderContent()
            },
            onRepickFund: { [weak self] in
                guard let self else { return }
                let picker = FundHoldingAddPickerViewController()
                picker.onPickFundOverride = { [weak self] chosen, brief in
                    guard let self, self.drafts.indices.contains(index) else { return }
                    self.drafts[index].matchedQuote = chosen
                    self.drafts[index].matchedBrief = brief
                    self.drafts[index].isMatching = false
                    self.renderContent()
                }
                self.navigationController?.pushViewController(picker, animated: true)
            }
        )
        present(sheet, animated: false)
    }

    @objc private func confirmImportTapped() {
        if !summary.hasAnyValue && drafts.isEmpty {
            presentPhotoPicker()
            return
        }

        let chosen = drafts.filter { $0.isSelected && $0.matchedQuote != nil }
        // 按最终入库主键 itemId 先去重再累加基线，避免同一基金代码在多张截图中重复匹配导致
        // MarketStore 字典覆盖后 baselineHoldingsAmount 大于实际入库总额、返回持仓页出现差额
        var orderedIds: [String] = []
        var dedupMap: [String: (holding: MarketHolding, quote: MarketQuote, amount: Double, holdProfit: Double, yesterday: Double)] = [:]

        for item in chosen {
            guard var quote = item.matchedQuote else { continue }
            let nav = (item.matchedBrief?.nav ?? 0) > 0 ? item.matchedBrief!.nav : (quote.price > 0 ? quote.price : 1.0)
            let dayPct = item.matchedBrief?.dayPct ?? quote.changePercent
            // 同步写入最新净值与日涨跌幅，保证回到持仓页首帧计算零误差
            quote.price = nav
            quote.changePercent = dayPct

            let shares = item.amount / nav
            let costTotal = max(0.01, item.amount - item.holdProfit)
            let costPrice = shares > 0 ? (costTotal / shares) : nav
            let prevNav = (dayPct != -100) ? (nav / (1.0 + dayPct / 100.0)) : nav
            let computedYest = shares * (nav - prevNav)

            let holding = MarketHolding(
                itemId: quote.id,
                shares: shares,
                costPrice: costPrice,
                pendingBuyAmount: 0,
                realizedProfit: 0,
                isAIP: item.isAIP,
                featureBadge: item.featureBadge,
                updatedAt: Date()
            )

            if let existing = dedupMap[quote.id] {
                if item.amount > existing.amount {
                    dedupMap[quote.id] = (holding, quote, item.amount, item.holdProfit, computedYest)
                }
            } else {
                orderedIds.append(quote.id)
                dedupMap[quote.id] = (holding, quote, item.amount, item.holdProfit, computedYest)
            }
        }

        var entries: [(MarketHolding, MarketQuote)] = []
        var importedAmountSum = 0.0
        var importedHoldProfitSum = 0.0
        var importedYesterdaySum = 0.0

        for id in orderedIds {
            guard let row = dedupMap[id] else { continue }
            entries.append((row.holding, row.quote))
            importedAmountSum += row.amount
            importedHoldProfitSum += row.holdProfit
            importedYesterdaySum += row.yesterday
        }

        // 当同时识别到顶部总资产与持仓明细时，按本次完整同步替换旧的基金持仓（避免上次误匹配残留导致重复累加与金额偏差）
        let isFullSync = summary.hasAnyValue && !entries.isEmpty

        let snapshot: FundHoldingsAccountSnapshot? = summary.hasAnyValue
            ? FundHoldingsAccountSnapshot(
                totalAmount: summary.totalAmount ?? (importedAmountSum + (summary.pendingBuyAmount ?? 0)),
                pendingBuyAmount: summary.pendingBuyAmount ?? 0,
                yesterdayProfit: summary.yesterdayProfit ?? importedYesterdaySum,
                holdProfit: summary.holdProfit ?? importedHoldProfitSum,
                cumulativeProfit: summary.cumulativeProfit ?? (summary.holdProfit ?? importedHoldProfitSum),
                baselineHoldingsAmount: importedAmountSum,
                baselineYesterdayProfit: importedYesterdaySum,
                baselineHoldProfit: importedHoldProfitSum,
                updatedAt: Date()
            )
            : nil

        guard !entries.isEmpty || snapshot != nil else { return }

        MarketStore.shared.saveFundHoldingsBatch(
            entries,
            snapshot: snapshot,
            replaceExistingFundHoldings: isFullSync
        )
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()

        if let holdingsVC = navigationController?.viewControllers.first(where: { $0 is MarketFundHoldingsViewController }) {
            navigationController?.popToViewController(holdingsVC, animated: true)
        } else {
            navigationController?.popViewController(animated: true)
        }
    }

    private func formatCurrency(_ v: Double, signed: Bool) -> String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 2
        let s = f.string(from: NSNumber(value: abs(v))) ?? String(format: "%.2f", abs(v))
        guard signed else { return s }
        if v > 0.004 { return "+\(s)" }
        if v < -0.004 { return "-\(s)" }
        return "0.00"
    }
}

private extension Array {
    subscript(safe idx: Int) -> Element? {
        indices.contains(idx) ? self[idx] : nil
    }
}

// MARK: - 核对顶部总资产底部半屏弹窗（带清晰字段名称 + 输入框，兼容浅/深色与液态玻璃）

final class FundAlipaySummaryEditSheetController: UIViewController, UITextFieldDelegate {

    private var summary: FundAlipayOCRSummary
    private let onSave: (FundAlipayOCRSummary) -> Void

    private let dimView = UIView()
    private let sheetCard = UIView()
    private let scrollView = UIScrollView()
    private let formStack = UIStackView()
    private let saveButton = UIButton(type: .system)
    private var sheetBottomConstraint: NSLayoutConstraint?

    private var fieldBoxes: [UIView] = []
    private var textFields: [UITextField] = []

    private struct FieldSpec {
        let title: String
        let hint: String?
        let placeholder: String
        let allowNegative: Bool
        let initialValue: Double?
    }

    init(summary: FundAlipayOCRSummary, onSave: @escaping (FundAlipayOCRSummary) -> Void) {
        self.summary = summary
        self.onSave = onSave
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
        modalTransitionStyle = .crossDissolve
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        setupUI()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleKeyboardChange(_:)),
            name: UIResponder.keyboardWillChangeFrameNotification,
            object: nil
        )
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        animateIn()
    }

    private func setupUI() {
        dimView.backgroundColor = UIColor.black.withAlphaComponent(0.45)
        dimView.alpha = 0
        dimView.translatesAutoresizingMaskIntoConstraints = false
        let tapBg = UITapGestureRecognizer(target: self, action: #selector(handleBackgroundTap))
        dimView.addGestureRecognizer(tapBg)
        view.addSubview(dimView)

        sheetCard.layer.cornerRadius = 24
        sheetCard.layer.cornerCurve = .continuous
        sheetCard.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        sheetCard.clipsToBounds = true
        sheetCard.zx_configureGlassSurface(
            cornerRadius: 24,
            level: .modal,
            solidBackground: FundSurfaceTheme.cardBackground,
            showsShadow: false
        )
        sheetCard.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(sheetCard)

        let grabber = UIView()
        grabber.backgroundColor = UIColor.label.withAlphaComponent(0.20)
        grabber.layer.cornerRadius = 2.2
        grabber.translatesAutoresizingMaskIntoConstraints = false

        let titleLbl = UILabel()
        titleLbl.text = "核对顶部总资产"
        titleLbl.font = .systemFont(ofSize: 16.5, weight: .bold)
        titleLbl.textColor = .label

        let subLbl = UILabel()
        subLbl.text = "可微调截图识别的总览数值"
        subLbl.font = .systemFont(ofSize: 12)
        subLbl.textColor = .secondaryLabel

        let titleCol = UIStackView(arrangedSubviews: [titleLbl, subLbl])
        titleCol.axis = .vertical
        titleCol.spacing = 2

        let closeBtn = UIButton(type: .system)
        closeBtn.setImage(
            UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13.5, weight: .semibold)),
            for: .normal
        )
        closeBtn.tintColor = .secondaryLabel
        closeBtn.backgroundColor = UIColor.secondarySystemFill
        closeBtn.layer.cornerRadius = 15
        closeBtn.translatesAutoresizingMaskIntoConstraints = false
        closeBtn.addTarget(self, action: #selector(dismissAnimated), for: .touchUpInside)

        let headerRow = UIStackView(arrangedSubviews: [titleCol, UIView(), closeBtn])
        headerRow.axis = .horizontal
        headerRow.alignment = .center
        headerRow.translatesAutoresizingMaskIntoConstraints = false

        let hairline = UIView()
        hairline.backgroundColor = FundSurfaceTheme.divider
        hairline.translatesAutoresizingMaskIntoConstraints = false

        scrollView.alwaysBounceVertical = true
        scrollView.keyboardDismissMode = .interactive
        scrollView.showsVerticalScrollIndicator = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        formStack.axis = .vertical
        formStack.spacing = 12
        formStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(formStack)

        let specs: [FieldSpec] = [
            FieldSpec(title: "总金额", hint: nil, placeholder: "请输入总金额", allowNegative: false, initialValue: summary.totalAmount),
            FieldSpec(title: "买入待确认", hint: "没有可留空或填 0", placeholder: "0.00", allowNegative: false, initialValue: summary.pendingBuyAmount),
            FieldSpec(title: "昨日收益", hint: "亏损请加负号", placeholder: "0.00", allowNegative: true, initialValue: summary.yesterdayProfit),
            FieldSpec(title: "持有收益", hint: "亏损请加负号", placeholder: "0.00", allowNegative: true, initialValue: summary.holdProfit),
            FieldSpec(title: "累计收益", hint: "亏损请加负号", placeholder: "0.00", allowNegative: true, initialValue: summary.cumulativeProfit),
        ]

        for (idx, spec) in specs.enumerated() {
            let row = makeFieldRow(spec: spec, tag: idx)
            formStack.addArrangedSubview(row)
        }

        let bottomBar = UIView()
        bottomBar.translatesAutoresizingMaskIntoConstraints = false

        saveButton.setTitle("保存修改", for: .normal)
        saveButton.titleLabel?.font = .systemFont(ofSize: 15.5, weight: .bold)
        saveButton.setTitleColor(.white, for: .normal)
        saveButton.backgroundColor = AppTheme.primaryColor
        saveButton.layer.cornerRadius = 13
        saveButton.layer.cornerCurve = .continuous
        saveButton.translatesAutoresizingMaskIntoConstraints = false
        saveButton.addTarget(self, action: #selector(saveTapped), for: .touchUpInside)
        bottomBar.addSubview(saveButton)

        sheetCard.addSubview(grabber)
        sheetCard.addSubview(headerRow)
        sheetCard.addSubview(hairline)
        sheetCard.addSubview(scrollView)
        sheetCard.addSubview(bottomBar)

        let bottomC = sheetCard.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        sheetBottomConstraint = bottomC

        NSLayoutConstraint.activate([
            dimView.topAnchor.constraint(equalTo: view.topAnchor),
            dimView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            dimView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            dimView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            sheetCard.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            sheetCard.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomC,
            sheetCard.heightAnchor.constraint(lessThanOrEqualTo: view.heightAnchor, multiplier: 0.72),

            grabber.topAnchor.constraint(equalTo: sheetCard.topAnchor, constant: 10),
            grabber.centerXAnchor.constraint(equalTo: sheetCard.centerXAnchor),
            grabber.widthAnchor.constraint(equalToConstant: 38),
            grabber.heightAnchor.constraint(equalToConstant: 4.4),

            closeBtn.widthAnchor.constraint(equalToConstant: 30),
            closeBtn.heightAnchor.constraint(equalToConstant: 30),

            headerRow.topAnchor.constraint(equalTo: grabber.bottomAnchor, constant: 12),
            headerRow.leadingAnchor.constraint(equalTo: sheetCard.leadingAnchor, constant: 18),
            headerRow.trailingAnchor.constraint(equalTo: sheetCard.trailingAnchor, constant: -18),

            hairline.topAnchor.constraint(equalTo: headerRow.bottomAnchor, constant: 12),
            hairline.leadingAnchor.constraint(equalTo: sheetCard.leadingAnchor, constant: 18),
            hairline.trailingAnchor.constraint(equalTo: sheetCard.trailingAnchor, constant: -18),
            hairline.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),

            scrollView.topAnchor.constraint(equalTo: hairline.bottomAnchor, constant: 6),
            scrollView.leadingAnchor.constraint(equalTo: sheetCard.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: sheetCard.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomBar.topAnchor),

            formStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 10),
            formStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -14),
            formStack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 18),
            formStack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -18),
            scrollView.heightAnchor.constraint(equalTo: formStack.heightAnchor, constant: 24).withPriority(.defaultHigh),

            bottomBar.leadingAnchor.constraint(equalTo: sheetCard.leadingAnchor),
            bottomBar.trailingAnchor.constraint(equalTo: sheetCard.trailingAnchor),
            bottomBar.bottomAnchor.constraint(equalTo: sheetCard.safeAreaLayoutGuide.bottomAnchor),

            saveButton.topAnchor.constraint(equalTo: bottomBar.topAnchor, constant: 8),
            saveButton.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor, constant: 18),
            saveButton.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor, constant: -18),
            saveButton.bottomAnchor.constraint(equalTo: bottomBar.bottomAnchor, constant: -12),
            saveButton.heightAnchor.constraint(equalToConstant: 46),
        ])

        sheetCard.transform = CGAffineTransform(translationX: 0, y: 420)
    }

    private func makeFieldRow(spec: FieldSpec, tag: Int) -> UIView {
        let nameLbl = UILabel()
        nameLbl.text = spec.title
        nameLbl.font = .systemFont(ofSize: 13, weight: .semibold)
        nameLbl.textColor = .label

        let topRow = UIStackView(arrangedSubviews: [nameLbl, UIView()])
        topRow.axis = .horizontal
        topRow.alignment = .center

        if let hint = spec.hint {
            let hintLbl = UILabel()
            hintLbl.text = hint
            hintLbl.font = .systemFont(ofSize: 11.5)
            hintLbl.textColor = .tertiaryLabel
            topRow.addArrangedSubview(hintLbl)
        }

        let box = UIView()
        box.backgroundColor = UIColor.secondarySystemFill
        box.layer.cornerRadius = 11
        box.layer.cornerCurve = .continuous
        box.layer.borderWidth = 1
        box.layer.borderColor = UIColor.clear.cgColor
        box.translatesAutoresizingMaskIntoConstraints = false

        let tf = UITextField()
        tf.tag = tag
        tf.delegate = self
        tf.font = .monospacedDigitSystemFont(ofSize: 15.5, weight: .semibold)
        tf.textColor = .label
        tf.placeholder = spec.placeholder
        tf.keyboardType = .decimalPad
        tf.clearButtonMode = .whileEditing
        tf.inputAccessoryView = makeKeyboardToolbar(allowNegative: spec.allowNegative, targetField: tf)
        if let v = spec.initialValue {
            tf.text = String(format: "%.2f", v)
        }
        tf.translatesAutoresizingMaskIntoConstraints = false

        let unitLbl = UILabel()
        unitLbl.text = "元"
        unitLbl.font = .systemFont(ofSize: 13, weight: .medium)
        unitLbl.textColor = .secondaryLabel
        unitLbl.setContentHuggingPriority(.required, for: .horizontal)
        unitLbl.translatesAutoresizingMaskIntoConstraints = false

        box.addSubview(tf)
        box.addSubview(unitLbl)
        NSLayoutConstraint.activate([
            box.heightAnchor.constraint(equalToConstant: 42),
            tf.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 12),
            tf.trailingAnchor.constraint(equalTo: unitLbl.leadingAnchor, constant: -6),
            tf.topAnchor.constraint(equalTo: box.topAnchor),
            tf.bottomAnchor.constraint(equalTo: box.bottomAnchor),

            unitLbl.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -12),
            unitLbl.centerYAnchor.constraint(equalTo: box.centerYAnchor),
        ])

        fieldBoxes.append(box)
        textFields.append(tf)

        let col = UIStackView(arrangedSubviews: [topRow, box])
        col.axis = .vertical
        col.spacing = 6
        return col
    }

    private func makeKeyboardToolbar(allowNegative: Bool, targetField: UITextField) -> UIToolbar {
        let bar = UIToolbar(frame: CGRect(x: 0, y: 0, width: UIScreen.main.bounds.width, height: 42))
        var items: [UIBarButtonItem] = []
        if allowNegative {
            let signBtn = UIBarButtonItem(title: "+/- 正负号", primaryAction: UIAction { [weak targetField] _ in
                guard let tf = targetField else { return }
                let cur = (tf.text ?? "").trimmingCharacters(in: .whitespaces)
                if cur.hasPrefix("-") {
                    tf.text = String(cur.dropFirst())
                } else if cur.hasPrefix("+") {
                    tf.text = "-" + String(cur.dropFirst())
                } else {
                    tf.text = "-" + cur
                }
            })
            signBtn.tintColor = AppTheme.primaryColor
            items.append(signBtn)
        }
        items.append(.flexibleSpace())
        let doneBtn = UIBarButtonItem(title: "完成", primaryAction: UIAction { [weak self] _ in
            self?.view.endEditing(true)
        })
        doneBtn.tintColor = AppTheme.primaryColor
        items.append(doneBtn)
        bar.items = items
        return bar
    }

    func textFieldDidBeginEditing(_ textField: UITextField) {
        for (i, box) in fieldBoxes.enumerated() {
            box.layer.borderColor = (i == textField.tag) ? AppTheme.primaryColor.cgColor : UIColor.clear.cgColor
        }
    }

    func textFieldDidEndEditing(_ textField: UITextField) {
        if fieldBoxes.indices.contains(textField.tag) {
            fieldBoxes[textField.tag].layer.borderColor = UIColor.clear.cgColor
        }
    }

    private func animateIn() {
        UIView.animate(
            withDuration: 0.30,
            delay: 0,
            usingSpringWithDamping: 0.88,
            initialSpringVelocity: 0.4,
            options: [.curveEaseOut]
        ) {
            self.dimView.alpha = 1
            self.sheetCard.transform = .identity
        }
    }

    @objc private func handleBackgroundTap() {
        if textFields.contains(where: { $0.isFirstResponder }) {
            view.endEditing(true)
        } else {
            dismissAnimated()
        }
    }

    @objc private func dismissAnimated() {
        view.endEditing(true)
        UIView.animate(withDuration: 0.22, animations: {
            self.dimView.alpha = 0
            self.sheetCard.transform = CGAffineTransform(translationX: 0, y: 420)
        }) { _ in
            self.dismiss(animated: false)
        }
    }

    @objc private func saveTapped() {
        view.endEditing(true)
        let parse: (Int) -> Double? = { idx in
            guard self.textFields.indices.contains(idx) else { return nil }
            let raw = (self.textFields[idx].text ?? "")
                .replacingOccurrences(of: ",", with: "")
                .replacingOccurrences(of: "，", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return Double(raw)
        }
        if let v = parse(0) { summary.totalAmount = v }
        if let v = parse(1) { summary.pendingBuyAmount = v }
        if let v = parse(2) { summary.yesterdayProfit = v }
        if let v = parse(3) { summary.holdProfit = v }
        if let v = parse(4) { summary.cumulativeProfit = v }

        let result = summary
        UIView.animate(withDuration: 0.20, animations: {
            self.dimView.alpha = 0
            self.sheetCard.transform = CGAffineTransform(translationX: 0, y: 420)
        }) { _ in
            self.dismiss(animated: false) {
                self.onSave(result)
            }
        }
    }

    @objc private func handleKeyboardChange(_ note: Notification) {
        guard let info = note.userInfo,
              let endFrame = info[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect
        else { return }
        let duration = (info[UIResponder.keyboardAnimationDurationUserInfoKey] as? TimeInterval) ?? 0.25
        let converted = view.convert(endFrame, from: nil)
        let overlap = max(0, view.bounds.maxY - converted.minY)
        sheetBottomConstraint?.constant = -overlap
        UIView.animate(withDuration: duration) {
            self.view.layoutIfNeeded()
        }
    }
}

private extension NSLayoutConstraint {
    func withPriority(_ p: UILayoutPriority) -> NSLayoutConstraint {
        priority = p
        return self
    }
}

// MARK: - 编辑单只识别持仓底部半屏弹窗（带清晰字段名称 + 重选对应基金，兼容浅/深色与液态玻璃）

final class FundAlipayDraftEditSheetController: UIViewController, UITextFieldDelegate {

    private let draft: FundAlipayOCRHoldingDraft
    private let onSave: (Double, Double) -> Void
    private let onRepickFund: () -> Void

    private let dimView = UIView()
    private let sheetCard = UIView()
    private var sheetBottomConstraint: NSLayoutConstraint?

    private var fieldBoxes: [UIView] = []
    private let amountField = UITextField()
    private let profitField = UITextField()

    init(
        draft: FundAlipayOCRHoldingDraft,
        onSave: @escaping (Double, Double) -> Void,
        onRepickFund: @escaping () -> Void
    ) {
        self.draft = draft
        self.onSave = onSave
        self.onRepickFund = onRepickFund
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
        modalTransitionStyle = .crossDissolve
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        setupUI()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleKeyboardChange(_:)),
            name: UIResponder.keyboardWillChangeFrameNotification,
            object: nil
        )
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        UIView.animate(
            withDuration: 0.30,
            delay: 0,
            usingSpringWithDamping: 0.88,
            initialSpringVelocity: 0.4,
            options: [.curveEaseOut]
        ) {
            self.dimView.alpha = 1
            self.sheetCard.transform = .identity
        }
    }

    private func setupUI() {
        dimView.backgroundColor = UIColor.black.withAlphaComponent(0.45)
        dimView.alpha = 0
        dimView.translatesAutoresizingMaskIntoConstraints = false
        dimView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handleBackgroundTap)))
        view.addSubview(dimView)

        sheetCard.layer.cornerRadius = 24
        sheetCard.layer.cornerCurve = .continuous
        sheetCard.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        sheetCard.clipsToBounds = true
        sheetCard.zx_configureGlassSurface(
            cornerRadius: 24,
            level: .modal,
            solidBackground: FundSurfaceTheme.cardBackground,
            showsShadow: false
        )
        sheetCard.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(sheetCard)

        let grabber = UIView()
        grabber.backgroundColor = UIColor.label.withAlphaComponent(0.20)
        grabber.layer.cornerRadius = 2.2
        grabber.translatesAutoresizingMaskIntoConstraints = false

        let titleLbl = UILabel()
        titleLbl.text = "编辑识别持仓"
        titleLbl.font = .systemFont(ofSize: 16.5, weight: .bold)
        titleLbl.textColor = .label

        let subLbl = UILabel()
        subLbl.text = "截图识别原名：\(draft.recognizedName)"
        subLbl.font = .systemFont(ofSize: 12)
        subLbl.textColor = .secondaryLabel
        subLbl.lineBreakMode = .byTruncatingTail

        let titleCol = UIStackView(arrangedSubviews: [titleLbl, subLbl])
        titleCol.axis = .vertical
        titleCol.spacing = 2

        let closeBtn = UIButton(type: .system)
        closeBtn.setImage(
            UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13.5, weight: .semibold)),
            for: .normal
        )
        closeBtn.tintColor = .secondaryLabel
        closeBtn.backgroundColor = UIColor.secondarySystemFill
        closeBtn.layer.cornerRadius = 15
        closeBtn.translatesAutoresizingMaskIntoConstraints = false
        closeBtn.addTarget(self, action: #selector(dismissAnimated), for: .touchUpInside)

        let headerRow = UIStackView(arrangedSubviews: [titleCol, closeBtn])
        headerRow.axis = .horizontal
        headerRow.alignment = .center
        headerRow.spacing = 10
        headerRow.translatesAutoresizingMaskIntoConstraints = false

        let hairline = UIView()
        hairline.backgroundColor = FundSurfaceTheme.divider
        hairline.translatesAutoresizingMaskIntoConstraints = false

        // 1. 对应基金切换卡片
        let fundCap = UILabel()
        fundCap.text = "对应基金"
        fundCap.font = .systemFont(ofSize: 13, weight: .semibold)
        fundCap.textColor = .label

        let fundPickerRow = UIControl()
        fundPickerRow.backgroundColor = UIColor.secondarySystemFill
        fundPickerRow.layer.cornerRadius = 12
        fundPickerRow.layer.cornerCurve = .continuous
        fundPickerRow.addTarget(self, action: #selector(repickTapped), for: .touchUpInside)

        let fName = UILabel()
        fName.text = draft.matchedQuote?.name ?? "尚未匹配到基金"
        fName.font = .systemFont(ofSize: 14, weight: .semibold)
        fName.textColor = draft.matchedQuote == nil ? .systemOrange : .label
        fName.numberOfLines = 2

        let fCode = UILabel()
        fCode.text = draft.matchedQuote.map { "基金代码：\($0.code)" } ?? "点击右侧手动选择对应基金"
        fCode.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        fCode.textColor = .secondaryLabel

        let fLeft = UIStackView(arrangedSubviews: [fName, fCode])
        fLeft.axis = .vertical
        fLeft.spacing = 3
        fLeft.isUserInteractionEnabled = false

        let changeBadge = UILabel()
        changeBadge.text = "  重选 ›  "
        changeBadge.font = .systemFont(ofSize: 12.5, weight: .semibold)
        changeBadge.textColor = AppTheme.primaryColor
        changeBadge.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.12)
        changeBadge.layer.cornerRadius = 11
        changeBadge.clipsToBounds = true
        changeBadge.setContentHuggingPriority(.required, for: .horizontal)
        changeBadge.heightAnchor.constraint(equalToConstant: 24).isActive = true
        changeBadge.isUserInteractionEnabled = false

        let fRow = UIStackView(arrangedSubviews: [fLeft, changeBadge])
        fRow.axis = .horizontal
        fRow.alignment = .center
        fRow.spacing = 10
        fRow.isUserInteractionEnabled = false
        fRow.translatesAutoresizingMaskIntoConstraints = false
        fundPickerRow.addSubview(fRow)
        NSLayoutConstraint.activate([
            fRow.topAnchor.constraint(equalTo: fundPickerRow.topAnchor, constant: 11),
            fRow.bottomAnchor.constraint(equalTo: fundPickerRow.bottomAnchor, constant: -11),
            fRow.leadingAnchor.constraint(equalTo: fundPickerRow.leadingAnchor, constant: 12),
            fRow.trailingAnchor.constraint(equalTo: fundPickerRow.trailingAnchor, constant: -12),
        ])

        let fundSection = UIStackView(arrangedSubviews: [fundCap, fundPickerRow])
        fundSection.axis = .vertical
        fundSection.spacing = 6

        // 2. 持有金额 + 持有收益输入行
        let amtRow = makeFieldBlock(
            title: "持有金额",
            hint: nil,
            field: amountField,
            tag: 0,
            initialText: String(format: "%.2f", draft.amount),
            placeholder: "请输入持有金额",
            allowNegative: false
        )
        let profitRow = makeFieldBlock(
            title: "持有收益",
            hint: "亏损请加负号",
            field: profitField,
            tag: 1,
            initialText: String(format: "%.2f", draft.holdProfit),
            placeholder: "0.00",
            allowNegative: true
        )

        let saveBtn = UIButton(type: .system)
        saveBtn.setTitle("保存修改", for: .normal)
        saveBtn.titleLabel?.font = .systemFont(ofSize: 15.5, weight: .bold)
        saveBtn.setTitleColor(.white, for: .normal)
        saveBtn.backgroundColor = AppTheme.primaryColor
        saveBtn.layer.cornerRadius = 13
        saveBtn.layer.cornerCurve = .continuous
        saveBtn.heightAnchor.constraint(equalToConstant: 46).isActive = true
        saveBtn.addTarget(self, action: #selector(saveTapped), for: .touchUpInside)

        let contentStack = UIStackView(arrangedSubviews: [fundSection, amtRow, profitRow, saveBtn])
        contentStack.axis = .vertical
        contentStack.spacing = 14
        contentStack.setCustomSpacing(18, after: profitRow)
        contentStack.translatesAutoresizingMaskIntoConstraints = false

        sheetCard.addSubview(grabber)
        sheetCard.addSubview(headerRow)
        sheetCard.addSubview(hairline)
        sheetCard.addSubview(contentStack)

        let bottomC = sheetCard.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        sheetBottomConstraint = bottomC

        NSLayoutConstraint.activate([
            dimView.topAnchor.constraint(equalTo: view.topAnchor),
            dimView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            dimView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            dimView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            sheetCard.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            sheetCard.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomC,

            grabber.topAnchor.constraint(equalTo: sheetCard.topAnchor, constant: 10),
            grabber.centerXAnchor.constraint(equalTo: sheetCard.centerXAnchor),
            grabber.widthAnchor.constraint(equalToConstant: 38),
            grabber.heightAnchor.constraint(equalToConstant: 4.4),

            closeBtn.widthAnchor.constraint(equalToConstant: 30),
            closeBtn.heightAnchor.constraint(equalToConstant: 30),

            headerRow.topAnchor.constraint(equalTo: grabber.bottomAnchor, constant: 12),
            headerRow.leadingAnchor.constraint(equalTo: sheetCard.leadingAnchor, constant: 18),
            headerRow.trailingAnchor.constraint(equalTo: sheetCard.trailingAnchor, constant: -18),

            hairline.topAnchor.constraint(equalTo: headerRow.bottomAnchor, constant: 12),
            hairline.leadingAnchor.constraint(equalTo: sheetCard.leadingAnchor, constant: 18),
            hairline.trailingAnchor.constraint(equalTo: sheetCard.trailingAnchor, constant: -18),
            hairline.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),

            contentStack.topAnchor.constraint(equalTo: hairline.bottomAnchor, constant: 14),
            contentStack.leadingAnchor.constraint(equalTo: sheetCard.leadingAnchor, constant: 18),
            contentStack.trailingAnchor.constraint(equalTo: sheetCard.trailingAnchor, constant: -18),
            contentStack.bottomAnchor.constraint(equalTo: sheetCard.safeAreaLayoutGuide.bottomAnchor, constant: -14),
        ])

        sheetCard.transform = CGAffineTransform(translationX: 0, y: 420)
    }

    private func makeFieldBlock(
        title: String,
        hint: String?,
        field: UITextField,
        tag: Int,
        initialText: String,
        placeholder: String,
        allowNegative: Bool
    ) -> UIView {
        let nameLbl = UILabel()
        nameLbl.text = title
        nameLbl.font = .systemFont(ofSize: 13, weight: .semibold)
        nameLbl.textColor = .label

        let topRow = UIStackView(arrangedSubviews: [nameLbl, UIView()])
        topRow.axis = .horizontal
        topRow.alignment = .center
        if let hint {
            let hintLbl = UILabel()
            hintLbl.text = hint
            hintLbl.font = .systemFont(ofSize: 11.5)
            hintLbl.textColor = .tertiaryLabel
            topRow.addArrangedSubview(hintLbl)
        }

        let box = UIView()
        box.backgroundColor = UIColor.secondarySystemFill
        box.layer.cornerRadius = 11
        box.layer.cornerCurve = .continuous
        box.layer.borderWidth = 1
        box.layer.borderColor = UIColor.clear.cgColor
        box.translatesAutoresizingMaskIntoConstraints = false

        field.tag = tag
        field.delegate = self
        field.text = initialText
        field.placeholder = placeholder
        field.font = .monospacedDigitSystemFont(ofSize: 15.5, weight: .semibold)
        field.textColor = .label
        field.keyboardType = .decimalPad
        field.clearButtonMode = .whileEditing
        field.inputAccessoryView = makeToolbar(allowNegative: allowNegative, targetField: field)
        field.translatesAutoresizingMaskIntoConstraints = false

        let unitLbl = UILabel()
        unitLbl.text = "元"
        unitLbl.font = .systemFont(ofSize: 13, weight: .medium)
        unitLbl.textColor = .secondaryLabel
        unitLbl.setContentHuggingPriority(.required, for: .horizontal)
        unitLbl.translatesAutoresizingMaskIntoConstraints = false

        box.addSubview(field)
        box.addSubview(unitLbl)
        NSLayoutConstraint.activate([
            box.heightAnchor.constraint(equalToConstant: 42),
            field.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 12),
            field.trailingAnchor.constraint(equalTo: unitLbl.leadingAnchor, constant: -6),
            field.topAnchor.constraint(equalTo: box.topAnchor),
            field.bottomAnchor.constraint(equalTo: box.bottomAnchor),

            unitLbl.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -12),
            unitLbl.centerYAnchor.constraint(equalTo: box.centerYAnchor),
        ])

        fieldBoxes.append(box)
        let col = UIStackView(arrangedSubviews: [topRow, box])
        col.axis = .vertical
        col.spacing = 6
        return col
    }

    private func makeToolbar(allowNegative: Bool, targetField: UITextField) -> UIToolbar {
        let bar = UIToolbar(frame: CGRect(x: 0, y: 0, width: UIScreen.main.bounds.width, height: 42))
        var items: [UIBarButtonItem] = []
        if allowNegative {
            let signBtn = UIBarButtonItem(title: "+/- 正负号", primaryAction: UIAction { [weak targetField] _ in
                guard let tf = targetField else { return }
                let cur = (tf.text ?? "").trimmingCharacters(in: .whitespaces)
                if cur.hasPrefix("-") { tf.text = String(cur.dropFirst()) }
                else if cur.hasPrefix("+") { tf.text = "-" + String(cur.dropFirst()) }
                else { tf.text = "-" + cur }
            })
            signBtn.tintColor = AppTheme.primaryColor
            items.append(signBtn)
        }
        items.append(.flexibleSpace())
        let doneBtn = UIBarButtonItem(title: "完成", primaryAction: UIAction { [weak self] _ in
            self?.view.endEditing(true)
        })
        doneBtn.tintColor = AppTheme.primaryColor
        items.append(doneBtn)
        bar.items = items
        return bar
    }

    func textFieldDidBeginEditing(_ textField: UITextField) {
        for (i, box) in fieldBoxes.enumerated() {
            box.layer.borderColor = (i == textField.tag) ? AppTheme.primaryColor.cgColor : UIColor.clear.cgColor
        }
    }

    func textFieldDidEndEditing(_ textField: UITextField) {
        if fieldBoxes.indices.contains(textField.tag) {
            fieldBoxes[textField.tag].layer.borderColor = UIColor.clear.cgColor
        }
    }

    @objc private func handleBackgroundTap() {
        if amountField.isFirstResponder || profitField.isFirstResponder {
            view.endEditing(true)
        } else {
            dismissAnimated()
        }
    }

    @objc private func dismissAnimated() {
        view.endEditing(true)
        UIView.animate(withDuration: 0.22, animations: {
            self.dimView.alpha = 0
            self.sheetCard.transform = CGAffineTransform(translationX: 0, y: 420)
        }) { _ in
            self.dismiss(animated: false)
        }
    }

    @objc private func repickTapped() {
        view.endEditing(true)
        UIView.animate(withDuration: 0.20, animations: {
            self.dimView.alpha = 0
            self.sheetCard.transform = CGAffineTransform(translationX: 0, y: 420)
        }) { _ in
            self.dismiss(animated: false) {
                self.onRepickFund()
            }
        }
    }

    @objc private func saveTapped() {
        view.endEditing(true)
        let clean: (String?) -> Double? = { raw in
            let s = (raw ?? "")
                .replacingOccurrences(of: ",", with: "")
                .replacingOccurrences(of: "，", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return Double(s)
        }
        let newAmt = clean(amountField.text) ?? draft.amount
        let newProf = clean(profitField.text) ?? draft.holdProfit
        UIView.animate(withDuration: 0.20, animations: {
            self.dimView.alpha = 0
            self.sheetCard.transform = CGAffineTransform(translationX: 0, y: 420)
        }) { _ in
            self.dismiss(animated: false) {
                self.onSave(newAmt, newProf)
            }
        }
    }

    @objc private func handleKeyboardChange(_ note: Notification) {
        guard let info = note.userInfo,
              let endFrame = info[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect
        else { return }
        let duration = (info[UIResponder.keyboardAnimationDurationUserInfoKey] as? TimeInterval) ?? 0.25
        let converted = view.convert(endFrame, from: nil)
        let overlap = max(0, view.bounds.maxY - converted.minY)
        sheetBottomConstraint?.constant = -overlap
        UIView.animate(withDuration: duration) {
            self.view.layoutIfNeeded()
        }
    }
}
