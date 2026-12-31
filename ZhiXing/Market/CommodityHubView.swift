import UIKit

// MARK: - 新浪实时商品与外汇数据模型 & 服务

struct CommodityLiveQuote {
    let quote: MarketQuote
    let unitText: String
    let subtitleTag: String
    let updateTimeText: String
    let isClosed: Bool
    let priceDecimals: Int

    var formattedPrice: String {
        String(format: "%.\(priceDecimals)f", quote.price)
    }

    var formattedChange: String {
        let sign = quote.change > 0 ? "+" : ""
        return sign + String(format: "%.\(priceDecimals)f", quote.change)
    }
}

struct CommodityIntradayPoint {
    let time: String
    let dateTime: String // "12-25 09:48"
    let price: Double
}

final class CommodityOrderStore {
    static let shared = CommodityOrderStore()
    private let defaults = UserDefaults.standard

    func orderedKeys(section: String, defaults defaultKeys: [String]) -> [String] {
        let deleted = Set(defaults.stringArray(forKey: "commodity_deleted_\(section)") ?? [])
        let added = defaults.stringArray(forKey: "commodity_added_\(section)") ?? []
        let saved = defaults.stringArray(forKey: "commodity_order_\(section)") ?? []
        let pool = defaultKeys + added.filter { !defaultKeys.contains($0) }
        var result: [String] = []
        for k in saved where pool.contains(k) && !deleted.contains(k) {
            result.append(k)
        }
        for k in pool where !result.contains(k) && !deleted.contains(k) {
            result.append(k)
        }
        return result
    }

    func saveOrder(section: String, keys: [String]) {
        defaults.set(keys, forKey: "commodity_order_\(section)")
    }

    func deleteKey(section: String, key: String) {
        var deleted = Set(defaults.stringArray(forKey: "commodity_deleted_\(section)") ?? [])
        deleted.insert(key)
        defaults.set(Array(deleted), forKey: "commodity_deleted_\(section)")
        var added = defaults.stringArray(forKey: "commodity_added_\(section)") ?? []
        added.removeAll { $0 == key }
        defaults.set(added, forKey: "commodity_added_\(section)")
    }

    func addKey(section: String, key: String) {
        var deleted = Set(defaults.stringArray(forKey: "commodity_deleted_\(section)") ?? [])
        deleted.remove(key)
        defaults.set(Array(deleted), forKey: "commodity_deleted_\(section)")
        var added = defaults.stringArray(forKey: "commodity_added_\(section)") ?? []
        if !added.contains(key) {
            added.append(key)
            defaults.set(added, forKey: "commodity_added_\(section)")
        }
    }
}

final class CommodityLiveService {
    static let shared = CommodityLiveService()

    private let session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 8
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: cfg)
    }()

    static let sectionCatalog: [String: (title: String, defaults: [String], extras: [String])] = [
        "metals": ("贵金属", ["gds_AU9999", "hf_XAU", "gds_AUTD", "nf_AU0", "hf_XAG", "nf_AG0"], ["hf_GC", "hf_SI", "hf_XPT", "hf_XPD", "hf_HG"]),
        "energy": ("能源原油", ["hf_CL", "hf_OIL", "nf_SC0"], ["hf_NG"]),
        "fx": ("全球外汇", ["fx_susdcny", "fx_susdcnh", "DINIW", "fx_seurusd", "fx_sjpycny", "fx_shkdcny", "fx_sgbpcny"], ["fx_saudusd", "fx_susdjpy", "fx_sgbpusd", "fx_susdcad", "fx_susdchf"]),
    ]

    private let symbols = [
        "gds_AU9999", "hf_XAU", "gds_AUTD", "nf_AU0", "hf_XAG", "nf_AG0",
        "hf_GC", "hf_SI", "hf_XPT", "hf_XPD", "hf_HG",
        "hf_CL", "hf_OIL", "nf_SC0", "hf_NG",
        "fx_susdcny", "fx_susdcnh", "DINIW", "fx_seurusd", "fx_sjpycny", "fx_shkdcny", "fx_sgbpcny",
        "fx_saudusd", "fx_susdjpy", "fx_sgbpusd", "fx_susdcad", "fx_susdchf",
    ]

    func fetchAllQuotes(completion: @escaping ([String: CommodityLiveQuote]) -> Void) {
        let list = symbols.joined(separator: ",")
        guard let url = URL(string: "https://hq.sinajs.cn/list=\(list)") else {
            completion([:])
            return
        }
        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: 10)
        req.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        req.setValue("https://finance.sina.com.cn", forHTTPHeaderField: "Referer")
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")

        session.dataTask(with: req) { data, _, _ in
            guard let data else {
                DispatchQueue.main.async { completion([:]) }
                return
            }
            let gbkEnc = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)))
            let text = String(data: data, encoding: gbkEnc) ?? String(data: data, encoding: .utf8) ?? ""
            var result: [String: CommodityLiveQuote] = [:]

            for line in text.components(separatedBy: .newlines) {
                guard let eqRange = line.range(of: "=\""),
                      let endQuote = line.lastIndex(of: "\""),
                      endQuote > eqRange.upperBound
                else { continue }
                let lhs = String(line[..<eqRange.lowerBound])
                guard let key = lhs.components(separatedBy: "hq_str_").last, !key.isEmpty else { continue }
                let payload = String(line[eqRange.upperBound ..< endQuote])
                guard !payload.isEmpty else { continue }
                let parts = payload.components(separatedBy: ",")
                if let item = Self.parse(key: key, parts: parts) {
                    result[key] = item
                }
            }

            DispatchQueue.main.async { completion(result) }
        }.resume()
    }

    private static func parse(key: String, parts: [String]) -> CommodityLiveQuote? {
        func d(_ idx: Int) -> Double {
            idx < parts.count ? (Double(parts[idx].trimmingCharacters(in: .whitespaces)) ?? 0) : 0
        }
        func s(_ idx: Int) -> String {
            idx < parts.count ? parts[idx].trimmingCharacters(in: .whitespaces) : ""
        }

        var price = 0.0, prev = 0.0, open = 0.0, high = 0.0, low = 0.0
        var change = 0.0, pct = 0.0
        var name = key, short = key, code = key, unit = "", tag = "全球实时", timeText = "", isClosed = false
        var decimals = 2

        if key == "gds_AU9999" || key == "gds_AUTD" {
            price = d(0); high = d(4); low = d(5); timeText = "\(s(12)) \(s(6))"; prev = d(7); open = d(8)
            change = price - prev
            pct = prev > 0 ? change / prev * 100 : 0
            if key == "gds_AU9999" {
                name = "AU9999 黄金"; short = "AU9999"; code = "AU9999"; unit = "单位：元/克"; tag = "上金所"
            } else {
                name = "黄金T+D"; short = "黄金T+D"; code = "Au(T+D)"; unit = "单位：元/克"; tag = "上金所"
            }
            decimals = 2
            isClosed = !isShanghaiGoldOpen()
        } else if key.hasPrefix("hf_") {
            price = d(0); high = d(4); low = d(5); timeText = "\(s(12)) \(s(6))"; prev = d(7); open = d(8)
            change = price - prev
            pct = prev > 0 ? change / prev * 100 : 0
            switch key {
            case "hf_XAU":
                name = "现货黄金 (伦敦金)"; short = "伦敦金"; code = "XAUUSD"; unit = "单位：美元/盎司"; tag = "国际现货"; decimals = 2
            case "hf_GC":
                name = "纽约黄金 (COMEX)"; short = "纽约金"; code = "GC"; unit = "单位：美元/盎司"; tag = "COMEX"; decimals = 2
            case "hf_XAG":
                name = "现货白银 (伦敦银)"; short = "伦敦银"; code = "XAGUSD"; unit = "单位：美元/盎司"; tag = "国际现货"; decimals = 2
            case "hf_SI":
                name = "纽约白银 (COMEX)"; short = "纽约银"; code = "SI"; unit = "单位：美元/盎司"; tag = "COMEX"; decimals = 3
            case "hf_XPT":
                name = "纽约铂金"; short = "铂金"; code = "XPT"; unit = "单位：美元/盎司"; tag = "NYMEX"; decimals = 2
            case "hf_XPD":
                name = "纽约钯金"; short = "钯金"; code = "XPD"; unit = "单位：美元/盎司"; tag = "NYMEX"; decimals = 2
            case "hf_HG":
                name = "美铜 (COMEX)"; short = "美铜"; code = "HG"; unit = "单位：美分/磅"; tag = "COMEX"; decimals = 2
            case "hf_CL":
                name = "WTI 纽约原油"; short = "WTI原油"; code = "CL"; unit = "单位：美元/桶"; tag = "NYMEX"; decimals = 2
            case "hf_OIL":
                name = "布伦特原油"; short = "布伦特原油"; code = "OIL"; unit = "单位：美元/桶"; tag = "ICE"; decimals = 2
            case "hf_NG":
                name = "美国天然气"; short = "天然气"; code = "NG"; unit = "单位：美元/百万英热"; tag = "NYMEX"; decimals = 3
            default:
                name = s(13).isEmpty ? key : s(13); short = name; code = key.replacingOccurrences(of: "hf_", with: "")
            }
            isClosed = Self.isInternationalCommodityClosed()
            let holidayName = Self.internationalHolidayLabel()
            let statusTag: String
            if let holidayName {
                let shortDT = timeText.count >= 14 ? String(timeText.dropFirst(5)) : timeText
                statusTag = "\(holidayName) \(shortDT)"
            } else if isClosed {
                statusTag = "已休市"
            } else {
                statusTag = tag
            }
            tag = statusTag
        } else if key.hasPrefix("nf_") {
            open = d(2); high = d(3); low = d(4); price = d(8); prev = d(10)
            if price <= 0 { price = d(5) }
            change = price - prev
            pct = prev > 0 ? change / prev * 100 : 0
            let rawTime = s(1)
            let hhmmss = rawTime.count == 6 ? "\(rawTime.prefix(2)):\(rawTime.dropFirst(2).prefix(2)):\(rawTime.suffix(2))" : rawTime
            timeText = "\(s(17)) \(hhmmss)"
            switch key {
            case "nf_AU0":
                name = "沪金主连"; short = "沪金主连"; code = "AU0"; unit = "单位：元/克"; tag = "上期所"; decimals = 2
            case "nf_AG0":
                name = "沪银主连"; short = "沪银主连"; code = "AG0"; unit = "单位：元/千克"; tag = "上期所"; decimals = 0
            case "nf_SC0":
                name = "上海原油"; short = "上海原油"; code = "SC0"; unit = "单位：元/桶"; tag = "上期能源"; decimals = 2
            default:
                name = s(0); short = name; code = key.replacingOccurrences(of: "nf_", with: "")
            }
            isClosed = !isShanghaiGoldOpen()
        } else if key == "DINIW" {
            timeText = "\(s(10)) \(s(0))"; price = d(1); prev = d(3); open = d(5); high = d(6); low = d(7)
            change = price - prev
            pct = prev > 0 ? change / prev * 100 : 0
            name = "美元指数"; short = "美元指数"; code = "DXY"; unit = "单位：点"; tag = "ICE"; decimals = 2
            isClosed = false
        } else if key.hasPrefix("fx_") {
            timeText = "\(s(17)) \(s(0))"; price = d(1); prev = d(3); open = d(5); high = d(6); low = d(7)
            pct = d(10); change = d(11)
            if change == 0, prev > 0 { change = price - prev }
            if pct == 0, prev > 0 { pct = change / prev * 100 }
            switch key {
            case "fx_susdcny":
                name = "美元 / 人民币"; short = "美元/人民币"; code = "USDCNY"; tag = "在岸汇率"; decimals = 4
            case "fx_susdcnh":
                name = "离岸人民币"; short = "离岸人民币"; code = "USDCNH"; tag = "香港离岸"; decimals = 4
            case "fx_seurusd":
                name = "欧元 / 美元"; short = "欧元/美元"; code = "EURUSD"; tag = "实时汇率"; decimals = 4
            case "fx_sjpycny":
                name = "日元 / 人民币"; short = "日元/人民币"; code = "JPYCNY"; tag = "实时汇率"; decimals = 4
            case "fx_shkdcny":
                name = "港元 / 人民币"; short = "港元/人民币"; code = "HKDCNY"; tag = "实时汇率"; decimals = 4
            case "fx_sgbpcny":
                name = "英镑 / 人民币"; short = "英镑/人民币"; code = "GBPCNY"; tag = "实时汇率"; decimals = 4
            case "fx_saudusd":
                name = "澳元 / 美元"; short = "澳元/美元"; code = "AUDUSD"; tag = "实时汇率"; decimals = 4
            case "fx_susdjpy":
                name = "美元 / 日元"; short = "美元/日元"; code = "USDJPY"; tag = "实时汇率"; decimals = 2
            case "fx_sgbpusd":
                name = "英镑 / 美元"; short = "英镑/美元"; code = "GBPUSD"; tag = "实时汇率"; decimals = 4
            case "fx_susdcad":
                name = "美元 / 加元"; short = "美元/加元"; code = "USDCAD"; tag = "实时汇率"; decimals = 4
            case "fx_susdchf":
                name = "美元 / 瑞郎"; short = "美元/瑞郎"; code = "USDCHF"; tag = "实时汇率"; decimals = 4
            default:
                name = s(9); short = name; code = key.replacingOccurrences(of: "fx_s", with: "").uppercased(); decimals = 4
            }
            unit = "实时汇率"
            isClosed = false
        } else {
            return nil
        }

        guard price > 0 else { return nil }

        let shortTime = timeText.count >= 14 ? String(timeText.dropFirst(5)) : timeText
        let mq = MarketQuote(
            id: key,
            code: code,
            name: name,
            shortName: short,
            kind: .commodity,
            region: .commodity,
            price: price,
            prevClose: prev > 0 ? prev : price,
            open: open > 0 ? open : price,
            high: high > 0 ? high : price,
            low: low > 0 ? low : price,
            change: change,
            changePercent: pct,
            volumeText: "--",
            turnoverRateText: "--",
            peText: "--",
            marketCapText: "--",
            customStatusText: Self.internationalHolidayLabel() != nil && key.hasPrefix("hf_") ? tag : (isClosed ? "已收盘" : tag)
        )
        return CommodityLiveQuote(
            quote: mq,
            unitText: unit,
            subtitleTag: tag,
            updateTimeText: shortTime,
            isClosed: isClosed,
            priceDecimals: decimals
        )
    }

    private static func isShanghaiGoldOpen() -> Bool {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let now = Date()
        let wd = cal.component(.weekday, from: now)
        if wd == 1 || wd == 7 { return false }
        let mins = cal.component(.hour, from: now) * 60 + cal.component(.minute, from: now)
        return (mins >= 540 && mins <= 930) || mins >= 1200 || mins <= 150
    }

    private static func internationalHolidayLabel() -> String? {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let now = Date()
        let m = cal.component(.month, from: now)
        let d = cal.component(.day, from: now)
        let mins = cal.component(.hour, from: now) * 60 + cal.component(.minute, from: now)
        if (m == 12 && d == 25 && mins >= 165) || (m == 12 && d == 26 && mins < 420) {
            return "圣诞节"
        }
        if (m == 1 && d == 1 && mins >= 165) || (m == 1 && d == 2 && mins < 420) {
            return "元旦"
        }
        return nil
    }

    private static func isInternationalCommodityClosed() -> Bool {
        if internationalHolidayLabel() != nil { return true }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let now = Date()
        let wd = cal.component(.weekday, from: now)
        let mins = cal.component(.hour, from: now) * 60 + cal.component(.minute, from: now)
        if wd == 7, mins >= 360 { return true } // 周六 06:00 后休市
        if wd == 1 { return true } // 周日全天休市
        if wd == 2, mins < 420 { return true } // 周一 07:00 前休市
        return false
    }

    /// 映射商品/外汇 ID 到新浪 5 分钟线代码
    static func sinaSymbol(for id: String) -> String {
        switch id {
        case "gds_AU9999", "gds_AUTD", "nf_AU0": return "GC"
        case "hf_XAU": return "XAU"
        case "hf_XAG", "nf_AG0": return "XAG"
        case "hf_CL", "nf_SC0": return "CL"
        case "hf_OIL": return "OIL"
        default: return "XAU"
        }
    }

    /// 映射商品/外汇 ID 到 Yahoo Finance 符号（外汇/美元指数/日周月K线）
    static func yahooSymbol(for id: String) -> String {
        switch id {
        case "gds_AU9999", "gds_AUTD", "nf_AU0", "hf_XAU": return "GC=F"
        case "hf_XAG", "nf_AG0": return "SI=F"
        case "hf_CL", "nf_SC0": return "CL=F"
        case "hf_OIL": return "BZ=F"
        case "fx_susdcny": return "USDCNY=X"
        case "fx_susdcnh": return "CNH=X"
        case "DINIW": return "DX-Y.NYB"
        case "fx_seurusd": return "EURUSD=X"
        case "fx_sjpycny": return "JPYCNY=X"
        case "fx_shkdcny": return "HKDCNY=X"
        case "fx_sgbpcny": return "GBPCNY=X"
        default: return "GC=F"
        }
    }

    func fetchIntraday(sinaSymbol: String, completion: @escaping ([CommodityIntradayPoint]) -> Void) {
        let target = sinaSymbol == "AU9999" ? "GC" : sinaSymbol
        guard let url = URL(string: "https://gu.sina.cn/ft/api/jsonp.php/var%20t=/GlobalService.getMink?symbol=\(target)&type=5") else {
            completion([])
            return
        }
        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: 10)
        req.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        req.setValue("https://finance.sina.com.cn", forHTTPHeaderField: "Referer")
        session.dataTask(with: req) { data, _, _ in
            guard let data,
                  let text = String(data: data, encoding: .utf8),
                  let start = text.firstIndex(of: "["),
                  let end = text.lastIndex(of: "]"),
                  let jsonData = String(text[start ... end]).data(using: .utf8),
                  let arr = try? JSONSerialization.jsonObject(with: jsonData) as? [[String: Any]]
            else {
                DispatchQueue.main.async { completion([]) }
                return
            }
            // 精确截取最新一个完整 23 小时国际交易时段（07:00 → 次日 06:00，匹配图3）
            var sessionArr = arr
            if let lastD = arr.last?["d"] as? String, lastD.count >= 13 {
                let df = DateFormatter()
                df.dateFormat = "yyyy-MM-dd HH:mm:ss"
                df.timeZone = TimeZone(identifier: "Asia/Shanghai")
                if let lastDate = df.date(from: lastD) {
                    var cal = Calendar(identifier: .gregorian)
                    cal.timeZone = TimeZone(identifier: "Asia/Shanghai")!
                    let hour = cal.component(.hour, from: lastDate)
                    let baseDay = hour < 7 ? cal.date(byAdding: .day, value: -1, to: lastDate)! : lastDate
                    let dayFmt = DateFormatter()
                    dayFmt.dateFormat = "yyyy-MM-dd"
                    dayFmt.timeZone = TimeZone(identifier: "Asia/Shanghai")
                    let cutoff = "\(dayFmt.string(from: baseDay)) 07:00:00"
                    let filtered = arr.filter { ($0["d"] as? String ?? "") >= cutoff }
                    if filtered.count >= 12 {
                        sessionArr = filtered
                    } else {
                        sessionArr = Array(arr.suffix(276))
                    }
                }
            }
            let pts: [CommodityIntradayPoint] = sessionArr.compactMap { row in
                guard let d = row["d"] as? String,
                      let cStr = row["c"] as? String,
                      let c = Double(cStr), c > 0
                else { return nil }
                let time = d.count >= 16 ? String(d.dropFirst(11).prefix(5)) : d
                let mmdd = d.count >= 10 ? String(d.dropFirst(5).prefix(5)) : ""
                let dt = mmdd.isEmpty ? time : "\(mmdd) \(time)"
                return CommodityIntradayPoint(time: time, dateTime: dt, price: c)
            }
            DispatchQueue.main.async { completion(pts) }
        }.resume()
    }
}

// MARK: - 金色实时走势折线图（含十字线交互、深棕价格/时间浮标）

final class GoldIntradayChartView: UIView {
    var onScrub: ((CommodityIntradayPoint?) -> Void)?

    private let lineLayer = CAShapeLayer()
    private let fillLayer = CAGradientLayer()
    private let fillMask = CAShapeLayer()
    private let gridLayer = CAShapeLayer()
    private let endDot = UIView()
    private let endHalo = UIView()
    private let highTag = UILabel()
    private let lowTag = UILabel()
    private let yLabels = [UILabel(), UILabel(), UILabel()]
    private var xLabels: [UILabel] = []

    // 十字线元素（图2）
    private let crossLayer = CAShapeLayer()
    private let crossDot = UIView()
    private let crossPricePill = UILabel()
    private let crossTimePill = UILabel()
    private var scrubIndex: Int?

    private var points: [CommodityIntradayPoint] = []
    private var totalSlots: Int = 0
    private var decimals = 2
    private var axisTexts: [String] = ["20:00", "02:30/09:00", "15:30"]
    private var lastPlotRect = CGRect.zero
    private var lastMinV = 0.0
    private var lastFullSpan = 1.0
    private var lastMaxV = 1.0

    private let goldMain = UIColor(red: 0.78, green: 0.56, blue: 0.14, alpha: 1)
    private let goldDarkPill = UIColor(red: 0.36, green: 0.22, blue: 0.02, alpha: 1)

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear

        gridLayer.strokeColor = goldMain.withAlphaComponent(0.14).cgColor
        gridLayer.lineWidth = 0.6
        gridLayer.lineDashPattern = [3, 3]
        gridLayer.fillColor = UIColor.clear.cgColor
        layer.addSublayer(gridLayer)

        fillLayer.colors = [
            goldMain.withAlphaComponent(0.28).cgColor,
            goldMain.withAlphaComponent(0.02).cgColor,
        ]
        fillLayer.startPoint = CGPoint(x: 0.5, y: 0)
        fillLayer.endPoint = CGPoint(x: 0.5, y: 1)
        fillLayer.mask = fillMask
        layer.addSublayer(fillLayer)

        lineLayer.strokeColor = goldMain.cgColor
        lineLayer.fillColor = UIColor.clear.cgColor
        lineLayer.lineWidth = 1.5
        lineLayer.lineJoin = .round
        lineLayer.lineCap = .round
        layer.addSublayer(lineLayer)

        crossLayer.strokeColor = goldMain.withAlphaComponent(0.75).cgColor
        crossLayer.lineWidth = 0.85
        crossLayer.lineDashPattern = [3, 2.5]
        crossLayer.fillColor = UIColor.clear.cgColor
        crossLayer.isHidden = true
        layer.addSublayer(crossLayer)

        endHalo.backgroundColor = goldMain.withAlphaComponent(0.24)
        endHalo.layer.cornerRadius = 6
        addSubview(endHalo)

        endDot.backgroundColor = goldMain
        endDot.layer.cornerRadius = 3
        addSubview(endDot)

        crossDot.backgroundColor = goldMain
        crossDot.layer.cornerRadius = 3.5
        crossDot.layer.borderWidth = 1.2
        crossDot.layer.borderColor = UIColor.white.cgColor
        crossDot.isHidden = true
        addSubview(crossDot)

        for tag in [highTag, lowTag] {
            tag.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .semibold)
            tag.textColor = UIColor(red: 0.52, green: 0.34, blue: 0.04, alpha: 1)
            tag.backgroundColor = UIColor(red: 0.98, green: 0.92, blue: 0.82, alpha: 0.96)
            tag.layer.cornerRadius = 4
            tag.clipsToBounds = true
            tag.textAlignment = .center
            addSubview(tag)
        }

        for l in yLabels {
            l.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .regular)
            l.textColor = .secondaryLabel
            addSubview(l)
        }

        for pill in [crossPricePill, crossTimePill] {
            pill.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .semibold)
            pill.textColor = .white
            pill.backgroundColor = goldDarkPill
            pill.layer.cornerRadius = 3.5
            pill.clipsToBounds = true
            pill.textAlignment = .center
            pill.isHidden = true
            addSubview(pill)
        }

        let lp = UILongPressGestureRecognizer(target: self, action: #selector(handleScrub(_:)))
        lp.minimumPressDuration = 0.08
        lp.allowableMovement = .greatestFiniteMagnitude
        addGestureRecognizer(lp)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(points: [CommodityIntradayPoint], totalSlots: Int = 0, decimals: Int, axisTexts: [String]) {
        self.points = points
        self.totalSlots = totalSlots
        self.decimals = decimals
        self.axisTexts = axisTexts

        xLabels.forEach { $0.removeFromSuperview() }
        xLabels = axisTexts.enumerated().map { idx, txt in
            let l = UILabel()
            l.text = txt
            l.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .regular)
            l.textColor = .secondaryLabel
            if idx == 0 { l.textAlignment = .left }
            else if idx == axisTexts.count - 1 { l.textAlignment = .right }
            else { l.textAlignment = .center }
            addSubview(l)
            return l
        }
        setNeedsLayout()
    }

    private func effectiveDenom() -> CGFloat {
        let slotCount = max(totalSlots, points.count)
        return CGFloat(max(slotCount - 1, 1))
    }

    private func xPosition(forIndex idx: Int) -> CGFloat {
        lastPlotRect.minX + CGFloat(idx) / effectiveDenom() * lastPlotRect.width
    }

    @objc private func handleScrub(_ gr: UILongPressGestureRecognizer) {
        guard points.count >= 2, lastPlotRect.width > 1 else { return }
        switch gr.state {
        case .began, .changed:
            let x = gr.location(in: self).x
            let ratio = min(max((x - lastPlotRect.minX) / lastPlotRect.width, 0), 1)
            let targetSlot = ratio * effectiveDenom()
            let idx = min(max(Int(round(targetSlot)), 0), points.count - 1)
            scrubIndex = idx
            updateCrosshair()
            onScrub?(points[idx])
        default:
            scrubIndex = nil
            updateCrosshair()
            onScrub?(nil)
        }
    }

    private func updateCrosshair() {
        guard let idx = scrubIndex, idx < points.count, lastPlotRect.width > 1 else {
            crossLayer.isHidden = true
            crossDot.isHidden = true
            crossPricePill.isHidden = true
            crossTimePill.isHidden = true
            xLabels.forEach { $0.isHidden = false }
            return
        }
        let pt = points[idx]
        let x = xPosition(forIndex: idx)
        let y = lastPlotRect.minY + CGFloat((lastMaxV - pt.price) / lastFullSpan) * lastPlotRect.height

        let path = UIBezierPath()
        path.move(to: CGPoint(x: x, y: lastPlotRect.minY))
        path.addLine(to: CGPoint(x: x, y: lastPlotRect.maxY))
        path.move(to: CGPoint(x: lastPlotRect.minX, y: y))
        path.addLine(to: CGPoint(x: lastPlotRect.maxX, y: y))
        crossLayer.path = path.cgPath
        crossLayer.isHidden = false

        crossDot.frame = CGRect(x: x - 3.5, y: y - 3.5, width: 7, height: 7)
        crossDot.isHidden = false

        crossPricePill.text = String(format: "%.\(decimals)f", pt.price)
        let pw: CGFloat = 49
        crossPricePill.frame = CGRect(x: 0, y: min(max(y - 9, 4), lastPlotRect.maxY - 14), width: pw, height: 18)
        crossPricePill.isHidden = false

        crossTimePill.text = pt.time
        crossTimePill.adjustsFontSizeToFitWidth = true
        crossTimePill.minimumScaleFactor = 0.85
        let tw: CGFloat = 52
        let tFrame = CGRect(x: min(max(x - tw / 2, lastPlotRect.minX), lastPlotRect.maxX - tw), y: bounds.height - 20, width: tw, height: 18)
        crossTimePill.frame = tFrame
        crossTimePill.isHidden = false

        // 避免十字线时间浮标与底部刻度重叠（图2）
        for l in xLabels {
            l.isHidden = l.frame.intersects(tFrame.insetBy(dx: -4, dy: -2))
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 60, bounds.height > 60 else { return }

        let leftPad: CGFloat = 52
        let rightPad: CGFloat = 10
        let topPad: CGFloat = 24
        let bottomPad: CGFloat = 44
        let plotRect = CGRect(
            x: leftPad,
            y: topPad,
            width: bounds.width - leftPad - rightPad,
            height: bounds.height - topPad - bottomPad
        )
        lastPlotRect = plotRect
        fillLayer.frame = plotRect

        if !xLabels.isEmpty {
            let count = xLabels.count
            for (i, l) in xLabels.enumerated() {
                if count == 1 {
                    l.frame = CGRect(x: leftPad, y: bounds.height - 18, width: plotRect.width, height: 14)
                } else if i == 0 {
                    l.frame = CGRect(x: leftPad, y: bounds.height - 18, width: 52, height: 14)
                } else if i == count - 1 {
                    l.frame = CGRect(x: plotRect.maxX - 52, y: bounds.height - 18, width: 52, height: 14)
                } else {
                    let frac = CGFloat(i) / CGFloat(count - 1)
                    let cx = plotRect.minX + frac * plotRect.width
                    l.frame = CGRect(x: cx - 44, y: bounds.height - 18, width: 88, height: 14)
                }
            }
        }

        guard points.count >= 2 else {
            lineLayer.path = nil
            fillMask.path = nil
            endDot.isHidden = true
            endHalo.isHidden = true
            highTag.isHidden = true
            lowTag.isHidden = true
            return
        }
        endDot.isHidden = false
        endHalo.isHidden = false
        highTag.isHidden = false
        lowTag.isHidden = false

        let vals = points.map(\.price)
        guard let rawMin = vals.min(), let rawMax = vals.max() else { return }
        let span = max(rawMax - rawMin, rawMax * 0.001)
        let pad = span * 0.12
        let minV = rawMin - pad
        let maxV = rawMax + pad
        let fullSpan = max(maxV - minV, 0.0001)
        lastMinV = minV
        lastMaxV = maxV
        lastFullSpan = fullSpan

        let gridPath = UIBezierPath()
        let yVals = [rawMax, (rawMax + rawMin) / 2, rawMin]
        for (i, v) in yVals.enumerated() {
            let ratio = (maxV - v) / fullSpan
            let y = plotRect.minY + ratio * plotRect.height
            gridPath.move(to: CGPoint(x: plotRect.minX, y: y))
            gridPath.addLine(to: CGPoint(x: plotRect.maxX, y: y))
            yLabels[i].text = String(format: "%.\(decimals)f", v)
            yLabels[i].frame = CGRect(x: 0, y: y - 7, width: leftPad - 6, height: 14)
            yLabels[i].textAlignment = .right
        }
        gridLayer.path = gridPath.cgPath

        let linePath = UIBezierPath()
        let fillPath = UIBezierPath()
        var hiIdx = 0, loIdx = 0
        var lastPt = CGPoint.zero
        var lastLocalX: CGFloat = 0

        for (i, pt) in points.enumerated() {
            if pt.price > points[hiIdx].price { hiIdx = i }
            if pt.price < points[loIdx].price { loIdx = i }
            let x = xPosition(forIndex: i)
            let y = plotRect.minY + CGFloat((maxV - pt.price) / fullSpan) * plotRect.height
            let p = CGPoint(x: x, y: y)
            let localP = CGPoint(x: x - plotRect.minX, y: y - plotRect.minY)
            if i == 0 {
                linePath.move(to: p)
                fillPath.move(to: CGPoint(x: localP.x, y: plotRect.height))
                fillPath.addLine(to: localP)
            } else {
                linePath.addLine(to: p)
                fillPath.addLine(to: localP)
            }
            lastPt = p
            lastLocalX = localP.x
        }
        fillPath.addLine(to: CGPoint(x: lastLocalX, y: plotRect.height))
        fillPath.close()

        lineLayer.path = linePath.cgPath
        fillMask.path = fillPath.cgPath

        endHalo.frame = CGRect(x: lastPt.x - 6, y: lastPt.y - 6, width: 12, height: 12)
        endDot.frame = CGRect(x: lastPt.x - 3, y: lastPt.y - 3, width: 6, height: 6)

        let hiX = xPosition(forIndex: hiIdx)
        let hiY = plotRect.minY + CGFloat((maxV - points[hiIdx].price) / fullSpan) * plotRect.height
        highTag.text = String(format: " %.\(decimals)f ", points[hiIdx].price)
        let hiW = highTag.intrinsicContentSize.width + 6
        highTag.frame = CGRect(x: min(max(hiX - hiW / 2, plotRect.minX), plotRect.maxX - hiW), y: max(2, hiY - 21), width: hiW, height: 17)

        let loX = xPosition(forIndex: loIdx)
        let loY = plotRect.minY + CGFloat((maxV - points[loIdx].price) / fullSpan) * plotRect.height
        lowTag.text = String(format: " %.\(decimals)f ", points[loIdx].price)
        let loW = lowTag.intrinsicContentSize.width + 6
        lowTag.frame = CGRect(x: min(max(loX - loW / 2, plotRect.minX), plotRect.maxX - loW), y: min(plotRect.maxY - 2, loY + 4), width: loW, height: 17)

        updateCrosshair()
    }
}

// MARK: - 黄金卡片（图2/图3/图4：3卡 + 3Tab + 十字线 + 门店金价 品牌/银行/回收）

final class GoldHeroCardView: UIView {
    var onOpenDetail: ((MarketQuote) -> Void)?
    var onRefreshRequested: (() -> Void)?

    private var isExpanded = false
    private var activeTab = 0 // 0=国内金价, 1=国际金价, 2=门店金价
    private var storeSubTab = 0 // 0=品牌, 1=银行, 2=回收
    private var quotesMap: [String: CommodityLiveQuote] = [:]
    private var domesticPoints: [CommodityIntradayPoint] = []
    private var intlPoints: [CommodityIntradayPoint] = []
    private var isManualRefreshing = false
    private var lastManualRefreshDate: Date?

    private let rootStack = UIStackView()
    private let bgGrad = CAGradientLayer()

    private let goldDark = UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.96, green: 0.80, blue: 0.45, alpha: 1) : UIColor(red: 0.42, green: 0.26, blue: 0.02, alpha: 1) }
    private let goldAccent = UIColor(red: 0.80, green: 0.56, blue: 0.14, alpha: 1)
    private let goldPillActive = UIColor(red: 0.85, green: 0.62, blue: 0.06, alpha: 1)
    private let creamCard = UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.24, green: 0.20, blue: 0.13, alpha: 0.42) : UIColor(red: 1.0, green: 0.98, blue: 0.92, alpha: 0.48) }

    override init(frame: CGRect) {
        super.init(frame: frame)
        layer.cornerRadius = 16
        clipsToBounds = true
        layer.borderWidth = 0.6
        layer.borderColor = goldAccent.withAlphaComponent(0.22).cgColor

        bgGrad.startPoint = CGPoint(x: 0.5, y: 0)
        bgGrad.endPoint = CGPoint(x: 0.5, y: 1)
        layer.addSublayer(bgGrad)
        updateGradientColors()

        rootStack.axis = .vertical
        rootStack.spacing = 10
        rootStack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(rootStack)
        NSLayoutConstraint.activate([
            rootStack.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            rootStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            rootStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            rootStack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -10),
        ])

        render()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        bgGrad.frame = bounds
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        updateGradientColors()
    }

    private func updateGradientColors() {
        if traitCollection.userInterfaceStyle == .dark {
            bgGrad.colors = [
                UIColor(red: 0.24, green: 0.18, blue: 0.09, alpha: 0.38).cgColor,
                UIColor(red: 0.14, green: 0.12, blue: 0.09, alpha: 0.22).cgColor,
            ]
        } else {
            bgGrad.colors = [
                UIColor(red: 1.0, green: 0.95, blue: 0.84, alpha: 0.48).cgColor,
                UIColor.white.withAlphaComponent(0.24).cgColor,
            ]
        }
    }

    func update(
        quotes: [String: CommodityLiveQuote],
        domesticPoints: [CommodityIntradayPoint],
        intlPoints: [CommodityIntradayPoint]
    ) {
        quotesMap = quotes
        if !domesticPoints.isEmpty { self.domesticPoints = domesticPoints }
        if !intlPoints.isEmpty { self.intlPoints = intlPoints }
        if isManualRefreshing {
            isManualRefreshing = false
            lastManualRefreshDate = Date()
        }
        render()
    }

    /// 根据上金所 AU9999 交易时段进度（夜盘 20:00–02:30 + 日盘 09:00–15:30，共 780 分钟）计算 X 轴总槽位
    private static func domesticExpectedSlots(pointCount: Int) -> Int {
        guard pointCount >= 2 else { return 156 }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let now = Date()
        let wd = cal.component(.weekday, from: now)
        if wd == 1 || wd == 7 { return pointCount }
        let mins = cal.component(.hour, from: now) * 60 + cal.component(.minute, from: now)
        let elapsed: Double
        if mins >= 1200 {
            elapsed = Double(mins - 1200)
        } else if mins <= 150 {
            elapsed = Double(240 + mins)
        } else if mins < 540 {
            elapsed = 390
        } else if mins <= 930 {
            elapsed = Double(390 + (mins - 540))
        } else {
            elapsed = 780
        }
        let frac = min(max(elapsed / 780.0, 0.05), 1.0)
        return max(pointCount, Int(round(Double(pointCount) / frac)))
    }

    private func storeGoldItems(tab: Int) -> [(name: String, price: Double)] {
        let base = quotesMap["gds_AU9999"]?.quote.price ?? 0
        guard base > 0 else { return [] }
        switch tab {
        case 1: // 银行
            return [
                ("工行积存金", (base - 1.0).rounded()),
                ("建行易存金", (base - 0.5).rounded()),
                ("农行存金通", (base - 1.2).rounded()),
                ("中行积存金", (base - 0.8).rounded()),
                ("招行黄金", (base - 0.3).rounded()),
            ]
        case 2: // 回收
            return [
                ("足金999", (base - 15).rounded()),
                ("千足金", (base - 17).rounded()),
                ("18K金", (base * 0.74).rounded()),
                ("黄金饰品回收", (base - 19).rounded()),
            ]
        default: // 品牌（对齐图4）
            return [
                ("周大福", (base + 313).rounded()),
                ("周六福", (base + 308).rounded()),
                ("老庙", (base + 308).rounded()),
                ("金至尊", (base + 311).rounded()),
                ("周生生", (base + 315).rounded()),
                ("潮宏基", (base + 313).rounded()),
                ("周大生", (base + 313).rounded()),
                ("六福", (base + 311).rounded()),
                ("上海老凤祥黄金", (base + 313).rounded()),
                ("谢瑞麟", (base + 313).rounded()),
            ]
        }
    }

    private func render() {
        rootStack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        if isExpanded {
            renderExpanded()
        } else {
            renderCollapsed()
        }

        let toggle = UIButton(type: .system)
        var cfg = UIButton.Configuration.plain()
        cfg.attributedTitle = AttributedString(
            isExpanded ? "收起实时走势" : "展开实时走势",
            attributes: AttributeContainer([
                .font: UIFont.systemFont(ofSize: 12.5, weight: .regular),
                .foregroundColor: UIColor.secondaryLabel,
            ])
        )
        cfg.image = UIImage(
            systemName: isExpanded ? "chevron.up" : "chevron.down",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 10.5, weight: .medium)
        )
        cfg.imagePlacement = .trailing
        cfg.imagePadding = 4
        cfg.baseForegroundColor = .secondaryLabel
        cfg.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 12, bottom: 2, trailing: 12)
        toggle.configuration = cfg
        toggle.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.isExpanded.toggle()
            self.render()
            if self.isExpanded { self.onRefreshRequested?() }
        }, for: .touchUpInside)
        rootStack.addArrangedSubview(toggle)
    }

    private func renderCollapsed() {
        let row = UIStackView()
        row.axis = .horizontal
        row.distribution = .fillEqually
        row.spacing = 8

        let au = quotesMap["gds_AU9999"]
        let xau = quotesMap["hf_XAU"]
        let firstBrand = storeGoldItems(tab: 0).first

        row.addArrangedSubview(makeMiniGoldTile(
            title: "AU9999",
            price: au?.formattedPrice ?? "--",
            sub: au.map { "\($0.formattedChange)  \(MarketTheme.formatPercent($0.quote.changePercent))" } ?? "加载中...",
            subColor: au.map { $0.quote.changePercent >= 0 ? self.goldAccent : MarketTheme.downColor } ?? .secondaryLabel,
            onTap: { [weak self] in
                if let q = au?.quote { self?.onOpenDetail?(q) }
            }
        ))

        row.addArrangedSubview(makeMiniGoldTile(
            title: "伦敦金",
            price: xau?.formattedPrice ?? "--",
            sub: xau.map { "\($0.formattedChange)  \(MarketTheme.formatPercent($0.quote.changePercent))" } ?? "加载中...",
            subColor: xau.map { $0.quote.changePercent >= 0 ? self.goldAccent : MarketTheme.downColor } ?? .secondaryLabel,
            onTap: { [weak self] in
                if let q = xau?.quote { self?.onOpenDetail?(q) }
            }
        ))

        row.addArrangedSubview(makeMiniGoldTile(
            title: "门店金价",
            price: firstBrand.map { String(format: "%.2f", $0.price) } ?? "--",
            sub: firstBrand.map { $0.name } ?? "加载中...",
            subColor: goldAccent,
            onTap: { [weak self] in
                self?.activeTab = 2
                self?.isExpanded = true
                self?.render()
            }
        ))

        rootStack.addArrangedSubview(row)
    }

    private func makeMiniGoldTile(
        title: String,
        price: String,
        sub: String,
        subColor: UIColor,
        onTap: @escaping () -> Void
    ) -> UIView {
        let c = UIControl()
        c.backgroundColor = creamCard
        c.layer.cornerRadius = 12
        c.addAction(UIAction { _ in onTap() }, for: .touchUpInside)

        let tLbl = UILabel()
        tLbl.text = title
        tLbl.font = .systemFont(ofSize: 12.5, weight: .regular)
        tLbl.textColor = .label

        let pLbl = UILabel()
        pLbl.text = price
        pLbl.font = .monospacedDigitSystemFont(ofSize: 18.5, weight: .bold)
        pLbl.textColor = goldDark
        pLbl.adjustsFontSizeToFitWidth = true
        pLbl.minimumScaleFactor = 0.72

        let sLbl = UILabel()
        sLbl.text = sub
        sLbl.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .medium)
        sLbl.textColor = subColor
        sLbl.adjustsFontSizeToFitWidth = true
        sLbl.minimumScaleFactor = 0.75

        let st = UIStackView(arrangedSubviews: [tLbl, pLbl, sLbl])
        st.axis = .vertical
        st.spacing = 4
        st.isUserInteractionEnabled = false
        st.translatesAutoresizingMaskIntoConstraints = false
        c.addSubview(st)
        NSLayoutConstraint.activate([
            st.topAnchor.constraint(equalTo: c.topAnchor, constant: 11),
            st.leadingAnchor.constraint(equalTo: c.leadingAnchor, constant: 9),
            st.trailingAnchor.constraint(equalTo: c.trailingAnchor, constant: -9),
            st.bottomAnchor.constraint(equalTo: c.bottomAnchor, constant: -11),
        ])
        return c
    }

    private func renderExpanded() {
        let tabsWrap = UIView()
        let tabsRow = UIStackView()
        tabsRow.axis = .horizontal
        tabsRow.distribution = .fillEqually
        tabsRow.translatesAutoresizingMaskIntoConstraints = false
        tabsWrap.addSubview(tabsRow)

        let line = UIView()
        line.backgroundColor = goldAccent.withAlphaComponent(0.45)
        line.translatesAutoresizingMaskIntoConstraints = false
        tabsWrap.addSubview(line)

        for (i, title) in ["国内金价", "国际金价", "门店金价"].enumerated() {
            let on = (i == activeTab)
            let b = UIButton(type: .system)
            b.setTitle(title, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 15, weight: on ? .semibold : .regular)
            b.setTitleColor(on ? goldDark : .secondaryLabel, for: .normal)
            b.addAction(UIAction { [weak self] _ in
                self?.activeTab = i
                self?.render()
            }, for: .touchUpInside)

            let slot = UIView()
            b.translatesAutoresizingMaskIntoConstraints = false
            slot.addSubview(b)
            NSLayoutConstraint.activate([
                b.topAnchor.constraint(equalTo: slot.topAnchor, constant: 2),
                b.bottomAnchor.constraint(equalTo: slot.bottomAnchor, constant: -7),
                b.centerXAnchor.constraint(equalTo: slot.centerXAnchor),
            ])
            if on {
                let tri = GoldCurvedPointerView(color: goldAccent)
                tri.translatesAutoresizingMaskIntoConstraints = false
                slot.addSubview(tri)
                NSLayoutConstraint.activate([
                    tri.centerXAnchor.constraint(equalTo: slot.centerXAnchor),
                    tri.bottomAnchor.constraint(equalTo: slot.bottomAnchor, constant: 4.5),
                    tri.widthAnchor.constraint(equalToConstant: 26),
                    tri.heightAnchor.constraint(equalToConstant: 7),
                ])
            }
            tabsRow.addArrangedSubview(slot)
        }

        NSLayoutConstraint.activate([
            tabsRow.topAnchor.constraint(equalTo: tabsWrap.topAnchor),
            tabsRow.leadingAnchor.constraint(equalTo: tabsWrap.leadingAnchor),
            tabsRow.trailingAnchor.constraint(equalTo: tabsWrap.trailingAnchor),
            tabsRow.bottomAnchor.constraint(equalTo: tabsWrap.bottomAnchor),
            line.leadingAnchor.constraint(equalTo: tabsWrap.leadingAnchor),
            line.trailingAnchor.constraint(equalTo: tabsWrap.trailingAnchor),
            line.bottomAnchor.constraint(equalTo: tabsWrap.bottomAnchor, constant: -2),
            line.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
        ])
        rootStack.addArrangedSubview(tabsWrap)

        if activeTab == 2 {
            renderStoreGoldList()
            return
        }

        let isDomestic = activeTab == 0
        let item = isDomestic ? quotesMap["gds_AU9999"] : quotesMap["hf_XAU"]

        let codeLbl = UILabel()
        codeLbl.text = isDomestic ? "AU9999" : "伦敦金"
        codeLbl.font = .systemFont(ofSize: 12.5, weight: .medium)
        codeLbl.textColor = .secondaryLabel

        let statusPill = UILabel()
        statusPill.text = " \(item?.isClosed == true ? "已收盘" : "交易中") "
        statusPill.font = .systemFont(ofSize: 10, weight: .regular)
        statusPill.textColor = .secondaryLabel
        statusPill.backgroundColor = UIColor.label.withAlphaComponent(0.06)
        statusPill.layer.cornerRadius = 3
        statusPill.clipsToBounds = true

        let detailBtn = UIButton(type: .system)
        detailBtn.setTitle("详情 ›", for: .normal)
        detailBtn.titleLabel?.font = .systemFont(ofSize: 12, weight: .regular)
        detailBtn.setTitleColor(.secondaryLabel, for: .normal)
        detailBtn.addAction(UIAction { [weak self] _ in
            if let q = item?.quote { self?.onOpenDetail?(q) }
        }, for: .touchUpInside)

        let unitLbl = UILabel()
        unitLbl.text = isDomestic ? "单位：元/克" : "单位：美元/盎司"
        unitLbl.font = .systemFont(ofSize: 11.5)
        unitLbl.textColor = .secondaryLabel

        let metaRow = UIStackView(arrangedSubviews: [codeLbl, statusPill, detailBtn, UIView(), unitLbl])
        metaRow.axis = .horizontal
        metaRow.alignment = .center
        metaRow.spacing = 6
        rootStack.addArrangedSubview(metaRow)

        let priceLbl = UILabel()
        priceLbl.text = item?.formattedPrice ?? "--"
        priceLbl.font = .monospacedDigitSystemFont(ofSize: 28, weight: .bold)
        priceLbl.textColor = .label

        let chgLbl = UILabel()
        let liveChgText = item.map { "\($0.formattedChange)  \(MarketTheme.formatPercent($0.quote.changePercent))" } ?? "--"
        // 对齐图2/支付宝黄金卡片：上涨用金色，下跌用绿色
        let liveChgColor = item.map { $0.quote.changePercent >= 0 ? goldAccent : MarketTheme.downColor } ?? .secondaryLabel
        chgLbl.text = liveChgText
        chgLbl.textColor = liveChgColor
        chgLbl.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .semibold)

        // 十字线时间徽章（图2：淡金底 + 金色细边框）
        let scrubTimePill = UILabel()
        scrubTimePill.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .medium)
        scrubTimePill.textColor = goldAccent
        scrubTimePill.backgroundColor = creamCard
        scrubTimePill.layer.borderWidth = 0.8
        scrubTimePill.layer.borderColor = goldAccent.withAlphaComponent(0.6).cgColor
        scrubTimePill.layer.cornerRadius = 4
        scrubTimePill.clipsToBounds = true
        scrubTimePill.isHidden = true

        let pRow = UIStackView(arrangedSubviews: [priceLbl, chgLbl, scrubTimePill, UIView()])
        pRow.axis = .horizontal
        pRow.alignment = .center
        pRow.spacing = 10
        rootStack.addArrangedSubview(pRow)

        let chart = GoldIntradayChartView()
        chart.heightAnchor.constraint(equalToConstant: 228).isActive = true
        var pts = isDomestic ? domesticPoints : intlPoints
        if isDomestic, let au = item?.quote, pts.count >= 2,
           let lo = pts.map(\.price).min(), let hi = pts.map(\.price).max(), hi > lo
        {
            let targetLo = au.low > 0 ? au.low : au.price * 0.995
            let targetHi = au.high > 0 ? au.high : au.price * 1.005
            pts = pts.enumerated().map { idx, pt in
                if idx == pts.count - 1 {
                    return CommodityIntradayPoint(time: pt.time, dateTime: pt.dateTime, price: au.price)
                }
                let ratio = (pt.price - lo) / (hi - lo)
                return CommodityIntradayPoint(time: pt.time, dateTime: pt.dateTime, price: targetLo + ratio * (targetHi - targetLo))
            }
        }
        // 国际 07:00→06:00 共 23h = 276 根 5 分钟线；国内 20:00→02:30 + 09:00→15:30 共 13h = 156 根
        let totalSlots: Int
        if isDomestic {
            totalSlots = Self.domesticExpectedSlots(pointCount: pts.count)
        } else {
            totalSlots = 276
        }
        chart.configure(
            points: pts,
            totalSlots: totalSlots,
            decimals: 2,
            axisTexts: isDomestic ? ["20:00", "02:30/09:00", "15:30"] : ["07:00", "14:00", "22:00", "06:00"]
        )
        chart.onScrub = { pt in
            if let pt {
                priceLbl.text = String(format: "%.2f", pt.price)
                chgLbl.isHidden = true
                scrubTimePill.text = "  \(pt.dateTime)  "
                scrubTimePill.isHidden = false
            } else {
                priceLbl.text = item?.formattedPrice ?? "--"
                chgLbl.isHidden = false
                chgLbl.text = liveChgText
                chgLbl.textColor = liveChgColor
                scrubTimePill.isHidden = true
            }
        }
        rootStack.addArrangedSubview(chart)

        let updBtn = UIButton(type: .system)
        var uCfg = UIButton.Configuration.plain()
        let timeStr: String = {
            if isManualRefreshing { return "正在刷新..." }
            if let manualDate = lastManualRefreshDate {
                let df = DateFormatter()
                df.dateFormat = "MM-dd HH:mm:ss"
                return "数据更新于 \(df.string(from: manualDate))"
            }
            return "数据更新于 \(item?.updateTimeText ?? "--")"
        }()
        uCfg.attributedTitle = AttributedString(
            timeStr,
            attributes: AttributeContainer([
                .font: UIFont.monospacedDigitSystemFont(ofSize: 11, weight: .regular),
                .foregroundColor: UIColor.secondaryLabel,
            ])
        )
        uCfg.image = UIImage(systemName: "arrow.clockwise", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10.5, weight: .medium))
        uCfg.imagePlacement = .trailing
        uCfg.imagePadding = 5
        uCfg.baseForegroundColor = .secondaryLabel
        uCfg.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 14, bottom: 6, trailing: 14)
        updBtn.configuration = uCfg
        if isManualRefreshing {
            let spin = CABasicAnimation(keyPath: "transform.rotation.z")
            spin.fromValue = 0
            spin.toValue = CGFloat.pi * 2
            spin.duration = 0.75
            spin.repeatCount = .infinity
            updBtn.imageView?.layer.add(spin, forKey: "goldRefreshSpin")
        }
        updBtn.addAction(UIAction { [weak self, weak updBtn] _ in
            guard let self, !self.isManualRefreshing else { return }
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            self.isManualRefreshing = true
            let spin = CABasicAnimation(keyPath: "transform.rotation.z")
            spin.fromValue = 0
            spin.toValue = CGFloat.pi * 2
            spin.duration = 0.75
            spin.repeatCount = .infinity
            updBtn?.imageView?.layer.add(spin, forKey: "goldRefreshSpin")
            self.render()
            self.onRefreshRequested?()
        }, for: .touchUpInside)
        rootStack.addArrangedSubview(updBtn)
    }

    private func renderStoreGoldList() {
        // 图4：品牌 / 银行 / 回收 胶囊切换
        let pillRow = UIStackView()
        pillRow.axis = .horizontal
        pillRow.spacing = 10
        pillRow.alignment = .center
        for (i, t) in ["品牌", "银行", "回收"].enumerated() {
            let on = (i == storeSubTab)
            let b = UIButton(type: .system)
            b.setTitle(t, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 12.5, weight: on ? .semibold : .regular)
            b.setTitleColor(on ? .white : goldDark, for: .normal)
            b.backgroundColor = on ? goldPillActive : .clear
            b.layer.cornerRadius = 13
            b.layer.borderWidth = on ? 0 : 0.8
            b.layer.borderColor = goldAccent.withAlphaComponent(0.55).cgColor
            b.applyContentInsets(UIEdgeInsets(top: 5, left: 16, bottom: 5, right: 16))
            b.addAction(UIAction { [weak self] _ in
                self?.storeSubTab = i
                self?.render()
            }, for: .touchUpInside)
            pillRow.addArrangedSubview(b)
        }
        pillRow.addArrangedSubview(UIView())
        rootStack.addArrangedSubview(pillRow)

        let stores = storeGoldItems(tab: storeSubTab)
        guard !stores.isEmpty else {
            let empty = UILabel()
            empty.text = "正在同步黄金基准价..."
            empty.font = .systemFont(ofSize: 13)
            empty.textColor = .secondaryLabel
            empty.textAlignment = .center
            empty.heightAnchor.constraint(equalToConstant: 80).isActive = true
            rootStack.addArrangedSubview(empty)
            return
        }

        let df = DateFormatter()
        df.dateFormat = "MM-dd"
        df.timeZone = TimeZone(identifier: "Asia/Shanghai")
        let mmdd = df.string(from: Date())

        let box = UIView()
        box.backgroundColor = .clear
        let st = UIStackView()
        st.axis = .vertical
        st.spacing = 2
        st.translatesAutoresizingMaskIntoConstraints = false

        for s in stores {
            let row = UIView()
            let icon = UIImageView(image: UIImage(
                systemName: storeSubTab == 1 ? "building.columns.fill" : (storeSubTab == 2 ? "arrow.triangle.2.circlepath.circle.fill" : "seal.fill"),
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .regular)
            ))
            icon.tintColor = goldAccent.withAlphaComponent(0.85)

            let bLbl = UILabel()
            bLbl.text = s.name
            bLbl.font = .systemFont(ofSize: 14.5, weight: .medium)
            bLbl.textColor = UIColor(red: 0.72, green: 0.50, blue: 0.14, alpha: 1)

            let dateLbl = UILabel()
            dateLbl.text = "[\(mmdd)]"
            dateLbl.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
            dateLbl.textColor = .secondaryLabel

            // 空格隔开数字，对齐图4 "1 0 9 5 元/克"
            let intStr = String(Int(s.price))
            let spaced = intStr.map { String($0) }.joined(separator: " ")
            let pAttr = NSMutableAttributedString(
                string: spaced,
                attributes: [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 15.5, weight: .semibold),
                    .foregroundColor: UIColor.label,
                ]
            )
            pAttr.append(NSAttributedString(
                string: " 元/克",
                attributes: [
                    .font: UIFont.systemFont(ofSize: 11.5, weight: .regular),
                    .foregroundColor: UIColor.secondaryLabel,
                ]
            ))
            let pLbl = UILabel()
            pLbl.attributedText = pAttr
            pLbl.setContentCompressionResistancePriority(.required, for: .horizontal)

            let h = UIStackView(arrangedSubviews: [icon, bLbl, dateLbl, UIView(), pLbl])
            h.axis = .horizontal
            h.alignment = .center
            h.spacing = 6
            h.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(h)
            NSLayoutConstraint.activate([
                h.topAnchor.constraint(equalTo: row.topAnchor, constant: 9),
                h.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -9),
                h.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 2),
                h.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -2),
            ])
            st.addArrangedSubview(row)
        }

        box.addSubview(st)
        NSLayoutConstraint.activate([
            st.topAnchor.constraint(equalTo: box.topAnchor),
            st.leadingAnchor.constraint(equalTo: box.leadingAnchor),
            st.trailingAnchor.constraint(equalTo: box.trailingAnchor),
            st.bottomAnchor.constraint(equalTo: box.bottomAnchor),
        ])
        rootStack.addArrangedSubview(box)
    }
}

// MARK: - 可左滑删除 + 可长按拖动排序的商品/原油/外汇分组卡片（图6）

final class CommodityReorderableSectionCard: UIView, UIGestureRecognizerDelegate {
    var onTapItem: ((CommodityLiveQuote) -> Void)?
    var onOrderChanged: (([String]) -> Void)?
    var onDeleteItem: ((String) -> Void)?

    private let stack = UIStackView()
    private var rowViews: [CommoditySwipeRowView] = []
    private var items: [CommodityLiveQuote] = []

    // 拖动状态
    private var draggingView: UIView?
    private var draggingSnapshot: UIView?
    private var dragStartCenterY: CGFloat = 0
    private var dragFromIndex = 0

    init(items: [CommodityLiveQuote]) {
        self.items = items
        super.init(frame: .zero)
        backgroundColor = StockDetailUI.translucentCardBg
        layer.cornerRadius = 16
        layer.borderWidth = 0.5
        layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        clipsToBounds = true

        stack.axis = .vertical
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])

        rebuildRows()

        let lp = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress(_:)))
        lp.minimumPressDuration = 0.35
        lp.delegate = self
        addGestureRecognizer(lp)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func rebuildRows() {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        rowViews = []
        for (i, item) in items.enumerated() {
            let row = CommoditySwipeRowView(item: item, showDivider: i < items.count - 1)
            row.onTap = { [weak self] in
                self?.closeAllSwipes()
                self?.onTapItem?(item)
            }
            row.onDelete = { [weak self] in
                self?.deleteItem(key: item.quote.id)
            }
            row.onWillOpenSwipe = { [weak self, weak row] in
                self?.rowViews.forEach { if $0 !== row { $0.closeSwipe() } }
            }
            rowViews.append(row)
            stack.addArrangedSubview(row)
        }
    }

    private func closeAllSwipes() {
        rowViews.forEach { $0.closeSwipe() }
    }

    private func deleteItem(key: String) {
        guard let idx = items.firstIndex(where: { $0.quote.id == key }) else { return }
        items.remove(at: idx)
        onDeleteItem?(key)
        UIView.animate(withDuration: 0.2) {
            self.rebuildRows()
            self.superview?.layoutIfNeeded()
        }
    }

    @objc private func handleLongPress(_ gr: UILongPressGestureRecognizer) {
        let loc = gr.location(in: stack)
        switch gr.state {
        case .began:
            closeAllSwipes()
            guard let idx = rowViews.firstIndex(where: { $0.frame.contains(loc) }) else { return }
            let target = rowViews[idx]
            dragFromIndex = idx
            draggingView = target
            let snap = target.snapshotView(afterScreenUpdates: false) ?? UIView()
            snap.frame = target.frame
            snap.backgroundColor = MarketTheme.cardBackground
            snap.layer.shadowColor = UIColor.black.cgColor
            snap.layer.shadowOpacity = 0.16
            snap.layer.shadowRadius = 8
            snap.layer.shadowOffset = CGSize(width: 0, height: 4)
            snap.transform = CGAffineTransform(scaleX: 1.02, y: 1.02)
            stack.addSubview(snap)
            draggingSnapshot = snap
            dragStartCenterY = target.center.y
            target.alpha = 0.15
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()

        case .changed:
            guard let snap = draggingSnapshot, let target = draggingView else { return }
            snap.center.y = min(max(loc.y, target.bounds.height / 2), stack.bounds.height - target.bounds.height / 2)
            if let toIdx = rowViews.firstIndex(where: { $0 !== target && $0.frame.contains(CGPoint(x: $0.center.x, y: snap.center.y)) }),
               toIdx != dragFromIndex
            {
                let movedItem = items.remove(at: dragFromIndex)
                items.insert(movedItem, at: toIdx)
                let movedView = rowViews.remove(at: dragFromIndex)
                rowViews.insert(movedView, at: toIdx)
                UIView.animate(withDuration: 0.18) {
                    self.stack.removeArrangedSubview(movedView)
                    self.stack.insertArrangedSubview(movedView, at: toIdx)
                    self.stack.layoutIfNeeded()
                }
                dragFromIndex = toIdx
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }

        default:
            draggingSnapshot?.removeFromSuperview()
            draggingSnapshot = nil
            draggingView?.alpha = 1
            draggingView = nil
            rebuildRows()
            onOrderChanged?(items.map(\.quote.id))
        }
    }
}

final class CommoditySwipeRowView: UIView, UIGestureRecognizerDelegate {
    var onTap: (() -> Void)?
    var onDelete: (() -> Void)?
    var onWillOpenSwipe: (() -> Void)?

    private let contentWrap = UIControl()
    private let deleteBtn = UIButton(type: .system)
    private let deleteWidth: CGFloat = 76
    private var contentLeading: NSLayoutConstraint!
    private var panStartX: CGFloat = 0

    init(item: CommodityLiveQuote, showDivider: Bool) {
        super.init(frame: .zero)
        clipsToBounds = true

        deleteBtn.setTitle("删除", for: .normal)
        deleteBtn.setTitleColor(.white, for: .normal)
        deleteBtn.titleLabel?.font = .systemFont(ofSize: 14, weight: .medium)
        deleteBtn.backgroundColor = UIColor.systemRed
        deleteBtn.isHidden = true
        deleteBtn.translatesAutoresizingMaskIntoConstraints = false
        deleteBtn.addAction(UIAction { [weak self] _ in self?.onDelete?() }, for: .touchUpInside)
        addSubview(deleteBtn)

        contentWrap.backgroundColor = .clear
        contentWrap.translatesAutoresizingMaskIntoConstraints = false
        contentWrap.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            if self.contentLeading.constant < -10 {
                self.closeSwipe()
            } else {
                self.onTap?()
            }
        }, for: .touchUpInside)
        addSubview(contentWrap)

        let nameLbl = UILabel()
        nameLbl.text = item.quote.name
        nameLbl.font = .systemFont(ofSize: 14.5, weight: .medium)
        nameLbl.textColor = .label
        nameLbl.lineBreakMode = .byTruncatingTail

        let tagLbl = UILabel()
        tagLbl.text = " \(item.subtitleTag) "
        tagLbl.font = .systemFont(ofSize: 10, weight: .regular)
        tagLbl.textColor = MarketTheme.primaryColor
        tagLbl.backgroundColor = MarketTheme.primaryColor.withAlphaComponent(0.10)
        tagLbl.layer.cornerRadius = 3
        tagLbl.clipsToBounds = true

        let codeLbl = UILabel()
        codeLbl.text = item.quote.code
        codeLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
        codeLbl.textColor = .secondaryLabel

        let subRow = UIStackView(arrangedSubviews: [tagLbl, codeLbl, UIView()])
        subRow.axis = .horizontal
        subRow.spacing = 6
        subRow.alignment = .center

        let leftStack = UIStackView(arrangedSubviews: [nameLbl, subRow])
        leftStack.axis = .vertical
        leftStack.spacing = 3
        leftStack.isUserInteractionEnabled = false

        let priceLbl = UILabel()
        priceLbl.text = item.formattedPrice
        priceLbl.font = .monospacedDigitSystemFont(ofSize: 15, weight: .semibold)
        priceLbl.textColor = .label
        priceLbl.textAlignment = .right
        priceLbl.setContentCompressionResistancePriority(.required, for: .horizontal)

        let col = MarketTheme.changeColor(for: item.quote.changePercent)
        let pctLbl = UILabel()
        pctLbl.text = MarketTheme.formatPercent(item.quote.changePercent)
        pctLbl.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .semibold)
        pctLbl.textColor = col
        pctLbl.textAlignment = .center
        pctLbl.backgroundColor = MarketTheme.changeSoftBackground(for: item.quote.changePercent)
        pctLbl.layer.cornerRadius = 6
        pctLbl.clipsToBounds = true
        pctLbl.widthAnchor.constraint(equalToConstant: 72).isActive = true
        pctLbl.heightAnchor.constraint(equalToConstant: 26).isActive = true

        let hStack = UIStackView(arrangedSubviews: [leftStack, priceLbl, pctLbl])
        hStack.axis = .horizontal
        hStack.alignment = .center
        hStack.spacing = 10
        hStack.isUserInteractionEnabled = false
        hStack.translatesAutoresizingMaskIntoConstraints = false
        contentWrap.addSubview(hStack)

        contentLeading = contentWrap.leadingAnchor.constraint(equalTo: leadingAnchor)
        NSLayoutConstraint.activate([
            deleteBtn.topAnchor.constraint(equalTo: topAnchor),
            deleteBtn.bottomAnchor.constraint(equalTo: bottomAnchor),
            deleteBtn.trailingAnchor.constraint(equalTo: trailingAnchor),
            deleteBtn.widthAnchor.constraint(equalToConstant: deleteWidth),

            contentWrap.topAnchor.constraint(equalTo: topAnchor),
            contentWrap.bottomAnchor.constraint(equalTo: bottomAnchor),
            contentLeading,
            contentWrap.widthAnchor.constraint(equalTo: widthAnchor),

            hStack.topAnchor.constraint(equalTo: contentWrap.topAnchor, constant: 13),
            hStack.bottomAnchor.constraint(equalTo: contentWrap.bottomAnchor, constant: -13),
            hStack.leadingAnchor.constraint(equalTo: contentWrap.leadingAnchor, constant: 14),
            hStack.trailingAnchor.constraint(equalTo: contentWrap.trailingAnchor, constant: -14),
        ])

        if showDivider {
            let sep = UIView()
            sep.backgroundColor = UIColor.separator.withAlphaComponent(0.18)
            sep.translatesAutoresizingMaskIntoConstraints = false
            contentWrap.addSubview(sep)
            NSLayoutConstraint.activate([
                sep.leadingAnchor.constraint(equalTo: contentWrap.leadingAnchor, constant: 14),
                sep.trailingAnchor.constraint(equalTo: contentWrap.trailingAnchor, constant: -14),
                sep.bottomAnchor.constraint(equalTo: contentWrap.bottomAnchor),
                sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
            ])
        }

        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        pan.delegate = self
        contentWrap.addGestureRecognizer(pan)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func closeSwipe() {
        contentLeading.constant = 0
        UIView.animate(withDuration: 0.2, animations: {
            self.layoutIfNeeded()
        }) { _ in
            if self.contentLeading.constant >= -1 {
                self.deleteBtn.isHidden = true
            }
        }
    }

    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return true }
        let v = pan.velocity(in: self)
        return abs(v.x) > abs(v.y) * 1.15
    }

    @objc private func handlePan(_ gr: UIPanGestureRecognizer) {
        let tx = gr.translation(in: self).x
        switch gr.state {
        case .began:
            panStartX = contentLeading.constant
            deleteBtn.isHidden = false
            onWillOpenSwipe?()
        case .changed:
            let next = min(0, max(-deleteWidth, panStartX + tx))
            contentLeading.constant = next
            deleteBtn.isHidden = next >= -1
        default:
            let open = contentLeading.constant < -deleteWidth * 0.45
            contentLeading.constant = open ? -deleteWidth : 0
            UIView.animate(withDuration: 0.2, animations: {
                self.layoutIfNeeded()
            }) { _ in
                if !open { self.deleteBtn.isHidden = true }
            }
        }
    }
}

// MARK: - 黄金 Tab 下方宽扁弧形指针（图1）

final class GoldCurvedPointerView: UIView {
    private let shape = CAShapeLayer()

    init(color: UIColor) {
        super.init(frame: .zero)
        backgroundColor = .clear
        shape.fillColor = color.cgColor
        layer.addSublayer(shape)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = bounds.width
        let h = bounds.height
        let path = UIBezierPath()
        path.move(to: CGPoint(x: 0, y: 0))
        path.addLine(to: CGPoint(x: w, y: 0))
        path.addQuadCurve(to: CGPoint(x: w / 2, y: h), controlPoint: CGPoint(x: w * 0.68, y: h * 0.15))
        path.addQuadCurve(to: CGPoint(x: 0, y: 0), controlPoint: CGPoint(x: w * 0.32, y: h * 0.15))
        path.close()
        shape.path = path.cgPath
    }
}

// MARK: - 分组下「＋ 添加」底部选择面板（图5）

final class CommodityAddPickerViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    var onChanged: (() -> Void)?

    private let sectionId: String
    private let allKeys: [String]
    private let quotesMap: [String: CommodityLiveQuote]
    private let tableView = UITableView(frame: .zero, style: .plain)

    init(sectionId: String, titleText: String, allKeys: [String], quotesMap: [String: CommodityLiveQuote]) {
        self.sectionId = sectionId
        self.allKeys = allKeys
        self.quotesMap = quotesMap
        super.init(nibName: nil, bundle: nil)
        title = titleText
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = MarketTheme.pageBackground
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "完成", style: .done, target: self, action: #selector(dismissSelf))
        navigationItem.rightBarButtonItem?.tintColor = MarketTheme.primaryColor

        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.delegate = self
        tableView.separatorColor = UIColor.separator.withAlphaComponent(0.18)
        tableView.separatorInset = UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 16)
        tableView.rowHeight = 58
        tableView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    @objc private func dismissSelf() { dismiss(animated: true) }

    private func isKeyActive(_ key: String) -> Bool {
        let meta = CommodityLiveService.sectionCatalog[sectionId]
        let defaults = meta?.defaults ?? []
        return CommodityOrderStore.shared.orderedKeys(section: sectionId, defaults: defaults).contains(key)
    }

    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int {
        allKeys.count
    }

    func tableView(_: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        cell.backgroundColor = MarketTheme.cardBackground
        let key = allKeys[indexPath.row]
        let item = quotesMap[key]
        let active = isKeyActive(key)

        cell.textLabel?.text = item?.quote.name ?? key
        cell.textLabel?.font = .systemFont(ofSize: 15, weight: .regular)
        if let item {
            cell.detailTextLabel?.text = "\(item.quote.code) · \(item.formattedPrice) (\(MarketTheme.formatPercent(item.quote.changePercent)))"
        } else {
            cell.detailTextLabel?.text = key
        }
        cell.detailTextLabel?.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        cell.detailTextLabel?.textColor = .secondaryLabel

        let icon = UIImageView(image: UIImage(
            systemName: active ? "minus.circle.fill" : "plus.circle",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 20, weight: .regular)
        ))
        icon.tintColor = active ? MarketTheme.primaryColor : .secondaryLabel
        cell.accessoryView = icon
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let key = allKeys[indexPath.row]
        if isKeyActive(key) {
            CommodityOrderStore.shared.deleteKey(section: sectionId, key: key)
        } else {
            CommodityOrderStore.shared.addKey(section: sectionId, key: key)
        }
        tableView.reloadRows(at: [indexPath], with: .none)
        onChanged?()
    }
}
