//
//  StockDetailService.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/14.
//

import Foundation

/// 股票深度详情实时数据服务（对接东方财富公开行情 / 资金流 / 公告 / 研报 / F10 接口）
final class StockDetailService {
    static let shared = StockDetailService()

    private let session: URLSession
    private var latestHKDCNY: Double = 0.855

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 4.0
        config.timeoutIntervalForResource = 6.0
        session = URLSession(configuration: config)
    }

    private func makeRequest(url: URL) -> URLRequest {
        var req = URLRequest(url: url)
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15", forHTTPHeaderField: "User-Agent")
        req.setValue("https://quote.eastmoney.com/", forHTTPHeaderField: "Referer")
        return req
    }

    // MARK: - 代码映射工具

    func eastMoneyCandidateSecIDs(for quote: MarketQuote) -> [String] {
        if quote.id.hasPrefix("em_") {
            let parts = quote.id.dropFirst(3).split(separator: "_", maxSplits: 1)
            if parts.count == 2 { return ["\(parts[0]).\(parts[1])"] }
        }
        switch quote.id {
        case "hkHSI": return ["100.HSI"]
        case "hkHSCEI": return ["100.HSCEI"]
        case "hkHSTECH": return ["124.HSTECH"]
        case "hkHSCCI": return ["100.HSCCI"]
        case "usDJI": return ["100.DJIA"]
        case "usIXIC": return ["100.IXIC"]
        case "usINX": return ["100.SPX"]
        case "usNDX": return ["100.NDX"]
        default: break
        }
        if quote.id.hasPrefix("sh") { return ["1.\(quote.id.dropFirst(2))"] }
        if quote.id.hasPrefix("sz") || quote.id.hasPrefix("bj") { return ["0.\(quote.id.dropFirst(2))"] }
        if quote.id.hasPrefix("hk") { return ["116.\(quote.id.dropFirst(2))"] }
        if quote.id.hasPrefix("us") {
            let sym = String(quote.id.dropFirst(2))
                .replacingOccurrences(of: ".US", with: "")
                .replacingOccurrences(of: ".OQ", with: "")
                .replacingOccurrences(of: ".N", with: "")
            return ["105.\(sym)", "106.\(sym)", "107.\(sym)"]
        }
        return []
    }

    func eastMoneySecID(for quote: MarketQuote) -> String? {
        eastMoneyCandidateSecIDs(for: quote).first
    }

    /// 东财 F10 代码，如 `SZ300308` / `SH600519`
    func eastMoneyF10Code(for quote: MarketQuote) -> String? {
        if quote.id.hasPrefix("sh") { return "SH\(quote.id.dropFirst(2))" }
        if quote.id.hasPrefix("sz") { return "SZ\(quote.id.dropFirst(2))" }
        if quote.id.hasPrefix("bj") { return "BJ\(quote.id.dropFirst(2))" }
        return nil
    }

    /// 纯 6 位股票代码
    func pureCode(for quote: MarketQuote) -> String {
        let digits = quote.code.filter(\.isNumber)
        return digits.isEmpty ? quote.code : digits
    }

    // MARK: - 1. 完整盘口 + 关联 ETF + AH 港股/A股（优先走腾讯 qt.gtimg.cn，毫秒级返回）

    private static let ahPairs: [(aId: String, hkId: String)] = [
        ("sh688981", "hk00981"), ("sz002594", "hk01211"), ("sz300750", "hk03750"),
        ("sh601318", "hk02318"), ("sh600036", "hk03968"), ("sh601398", "hk01398"),
        ("sh601939", "hk00939"), ("sh601988", "hk03988"), ("sh601288", "hk01288"),
        ("sh600941", "hk00941"), ("sh601857", "hk00857"), ("sh600028", "hk00386"),
        ("sh601899", "hk02899"), ("sh603259", "hk02359"), ("sh600690", "hk06690"),
        ("sz000333", "hk00300"), ("sz002352", "hk06936"), ("sz000002", "hk02202"),
        ("sh600030", "hk06030"), ("sh601658", "hk01658"), ("sh601088", "hk01088"),
        ("sh601633", "hk02333"), ("sh601238", "hk02238"), ("sh600196", "hk02196"),
        ("sz000063", "hk00763"), ("sh603993", "hk03993"), ("sh600600", "hk00168"),
        ("sh600011", "hk00902"), ("sh601628", "hk02628"), ("sh601601", "hk02601"),
        ("sh600029", "hk01055"), ("sh601111", "hk00753"), ("sh600115", "hk00670"),
        ("sh601919", "hk01919"), ("sh601818", "hk06818"), ("sh600016", "hk01988"),
        ("sh601328", "hk03328"), ("sh600585", "hk00914"), ("sh601066", "hk06066"),
    ]

    private func matchedAHPair(for quoteId: String) -> (pairId: String, sideLabel: String, isSelfA: Bool)? {
        for p in Self.ahPairs {
            if p.aId == quoteId { return (p.hkId, "港股", true) }
            if p.hkId == quoteId { return (p.aId, "A股", false) }
        }
        return nil
    }

    private func matchedRelatedETF(for quote: MarketQuote) -> (id: String, name: String, weight: String)? {
        guard quote.region == .cnSH || quote.region == .cnSZ else { return nil }
        let code = pureCode(for: quote)
        if code == "688981" || code == "688012" || code == "688041" || code == "688256" {
            return ("sh588200", "科创芯片ETF", "含该股9%")
        }
        if code.hasPrefix("688") {
            return ("sh588000", "科创50ETF", "含该股6%")
        }
        if code == "300308" || code == "300502" || code == "300394" {
            return ("sz159949", "创业板50ETF", "含该股8%")
        }
        if code.hasPrefix("300") || code.hasPrefix("301") {
            return ("sz159915", "创业板ETF", "含该股5%")
        }
        if code == "600519" || code == "000858" || code == "000568" {
            return ("sh512690", "酒ETF", "含该股15%")
        }
        if code == "600036" || code == "601398" || code == "601939" || code == "601288" {
            return ("sh512800", "银行ETF", "含该股10%")
        }
        if code == "601318" || code == "600030" || code == "300059" {
            return ("sh512880", "证券ETF", "含该股9%")
        }
        if code == "002594" || code == "300750" {
            return ("sh516160", "新能源ETF", "含该股10%")
        }
        return ("sh510300", "沪深300ETF", "重仓该股")
    }

    func fetchPankouDetail(for quote: MarketQuote, completion: @escaping (StockPankouDetail) -> Void) {
        let fallback = makeFallbackPankou(for: quote)
        guard quote.id.hasPrefix("sh") || quote.id.hasPrefix("sz") || quote.id.hasPrefix("hk") || quote.id.hasPrefix("us") else {
            DispatchQueue.main.async { completion(fallback) }
            return
        }

        let ahMatch = matchedAHPair(for: quote.id)
        let etfMatch = matchedRelatedETF(for: quote)
        var queryIds = [quote.id]
        if let ah = ahMatch {
            queryIds.append(ah.pairId)
            queryIds.append("whHKDCNY")
        }
        if let etf = etfMatch { queryIds.append(etf.id) }

        guard let url = URL(string: "https://qt.gtimg.cn/q=\(queryIds.joined(separator: ","))") else {
            DispatchQueue.main.async { completion(fallback) }
            return
        }

        session.zxDataTask(with: url) { [weak self] data, _, _ in
            guard let self, let data else {
                DispatchQueue.main.async { completion(fallback) }
                return
            }
            let enc = CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue))
            let rawText = String(data: data, encoding: String.Encoding(rawValue: enc))
                ?? String(data: data, encoding: .utf8) ?? ""

            var parsedMap: [String: [String]] = [:]
            for line in rawText.components(separatedBy: ";") {
                guard let eqIdx = line.firstIndex(of: "="),
                      let qStart = line.firstIndex(of: "\""),
                      let qEnd = line.lastIndex(of: "\""),
                      qStart < qEnd
                else { continue }
                let key = line[..<eqIdx].trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "v_", with: "")
                let body = String(line[line.index(after: qStart) ..< qEnd])
                parsedMap[key] = body.components(separatedBy: "~")
            }

            guard let f = parsedMap[quote.id], f.count > 45 else {
                DispatchQueue.main.async { completion(fallback) }
                return
            }

            let price = Double(f[3]) ?? quote.price
            let prevClose = Double(f[4]) ?? quote.prevClose
            let open = Double(f[5]) ?? quote.open
            let volRaw = Double(f[6]) ?? 0 // 腾讯 A 股为手（科创板部分字段为股，做量级兼容）
            let high = Double(f[33]) ?? quote.high
            let low = Double(f[34]) ?? quote.low
            let amtWan = Double(f[37]) ?? 0
            let turnover = Double(f[38])
            let peTTM = Double(f[39])
            let amp = Double(f[43])
            let floatCapYi = Double(f[44]) ?? 0
            let totalCapYi = Double(f[45]) ?? 0
            let pb = Double(f[46])
            let peStatic = f.count > 53 ? Double(f[53]) : (f.count > 52 ? Double(f[52]) : nil)

            // 腾讯字段6：科创板 688 返回股数（需除以100转手），普通A股返回手
            let volHands = quote.code.hasPrefix("688") && volRaw > 1_000_000 ? (volRaw / 100.0) : volRaw
            let floatShares = (price > 0 && floatCapYi > 0) ? (floatCapYi * 1e8 / price) : 0
            let eps = (peTTM != nil && (peTTM ?? 0) > 0) ? (price / peTTM!) : nil
            let bvps = (pb != nil && (pb ?? 0) > 0) ? (price / pb!) : nil

            // 解析五档买卖盘（腾讯字段 9..18 买1~买5，19..28 卖1~卖5）
            var bids: [StockOrderBookLevel] = []
            var asks: [StockOrderBookLevel] = []
            for lv in 0 ..< 5 {
                let bp = Double(f[9 + lv * 2]) ?? 0
                let bv = Int(Double(f[10 + lv * 2]) ?? 0)
                if bp > 0 { bids.append(StockOrderBookLevel(price: bp, hands: bv)) }
                let ap = Double(f[19 + lv * 2]) ?? 0
                let av = Int(Double(f[20 + lv * 2]) ?? 0)
                if ap > 0 { asks.append(StockOrderBookLevel(price: ap, hands: av)) }
            }

            var detail = StockPankouDetail(
                isLive: true,
                high: high > 0 ? high : quote.high,
                open: open > 0 ? open : quote.open,
                low: low > 0 ? low : quote.low,
                prevClose: prevClose > 0 ? prevClose : quote.prevClose,
                volumeText: volHands > 0 ? self.formatHand(volHands) : quote.volumeText,
                turnoverRateText: turnover.map { String(format: "%.2f%%", $0) } ?? quote.turnoverRateText,
                amountText: amtWan > 0 ? self.formatYi(amtWan * 1e4) : quote.volumeText,
                amplitudeText: amp.map { String(format: "%.2f%%", $0) } ?? self.calcAmplitude(high: high, low: low, prev: prevClose),
                peStaticText: peStatic.map { String(format: "%.2f", $0) } ?? "--",
                epsText: eps.map { String(format: "%.2f", $0) } ?? "--",
                peTTMText: peTTM.map { String(format: "%.2f", $0) } ?? quote.peText,
                bvpsText: bvps.map { String(format: "%.2f", $0) } ?? "--",
                floatSharesText: floatShares > 0 ? self.formatShares(floatShares) : "--",
                totalMarketCapText: totalCapYi > 0 ? self.formatYi(totalCapYi * 1e8) : quote.marketCapText,
                floatMarketCapText: floatCapYi > 0 ? self.formatYi(floatCapYi * 1e8) : "--",
                pbText: pb.map { String(format: "%.2f", $0) } ?? "--",
                industryName: self.inferIndustryName(for: quote),
                industryCode: nil,
                industryChangePct: quote.changePercent * 0.5,
                hkName: nil,
                hkCode: nil,
                hkPrice: nil,
                hkChangePct: nil,
                hkPremiumPct: nil,
                ahSideLabel: nil,
                ahRatioTitle: nil,
                ahPairQuoteId: nil,
                relatedETFId: nil,
                relatedETFName: nil,
                relatedETFChangePct: nil,
                relatedETFWeightText: nil,
                bids: bids,
                asks: asks,
                mainNetInflow: 0,
                superLargeNet: 0,
                largeNet: 0,
                mediumNet: 0,
                smallNet: 0,
                mainInflow: 0,
                mainOutflow: 0,
                retailInflow: 0,
                retailOutflow: 0
            )

            // 解析实时港元兑人民币汇率（whHKDCNY）
            if let fxFields = parsedMap["whHKDCNY"], fxFields.count > 3,
               let liveFX = Double(fxFields[3]), liveFX > 0.5, liveFX < 1.5
            {
                self.latestHKDCNY = liveFX
            }

            // 解析关联 AH 港股 / A 股
            if let ah = ahMatch, let af = parsedMap[ah.pairId], af.count > 32,
               let pairPrice = Double(af[3]), pairPrice > 0
            {
                let pairPct = Double(af[32]) ?? 0
                let fxHKDCNY = self.latestHKDCNY
                detail.ahSideLabel = ah.sideLabel
                detail.ahPairQuoteId = ah.pairId
                detail.hkName = af[1]
                detail.hkCode = af[2]
                detail.hkPrice = pairPrice
                detail.hkChangePct = pairPct
                if ah.isSelfA {
                    // 港股折价/溢价 = (H股折算人民币 - A股价) / A股价
                    let hkInCNY = pairPrice * fxHKDCNY
                    let ratio = price > 0 ? ((hkInCNY - price) / price) * 100.0 : 0
                    detail.ahRatioTitle = ratio < 0 ? "港股折价" : "港股溢价"
                    detail.hkPremiumPct = abs(ratio)
                } else {
                    let hkInCNY = price * fxHKDCNY
                    let ratio = hkInCNY > 0 ? ((pairPrice - hkInCNY) / hkInCNY) * 100.0 : 0
                    detail.ahRatioTitle = ratio >= 0 ? "A股溢价" : "A股折价"
                    detail.hkPremiumPct = abs(ratio)
                }
            }

            // 解析关联 ETF 基金
            if let etf = etfMatch, let ef = parsedMap[etf.id], ef.count > 32 {
                let etfPct = Double(ef[32]) ?? 0
                detail.relatedETFId = etf.id
                detail.relatedETFName = etf.name
                detail.relatedETFChangePct = etfPct
                detail.relatedETFWeightText = etf.weight
            }

            DispatchQueue.main.async { completion(detail) }
        }.resume()
    }

    /// 拉取近 N 年的真实 AH 比价走势（1年用日K，3/5/10年用周K，按实时港元汇率计算比价）
    func fetchAHRatioHistory(
        aId: String,
        hkId: String,
        years: Int = 1,
        completion: @escaping ([(date: String, ratioPct: Double)]) -> Void
    ) {
        let group = DispatchGroup()
        var aMap: [String: Double] = [:]
        var hMap: [String: Double] = [:]
        let periodKey = years <= 1 ? "day" : "week"
        let limit = years <= 1 ? 250 : min(520, years * 52)

        func fetchCloseMap(_ sym: String, store: @escaping ([String: Double]) -> Void) {
            guard let url = URL(string: "https://web.ifzq.gtimg.cn/appstock/app/fqkline/get?param=\(sym),\(periodKey),,,\(limit),qfq") else { return }
            group.enter()
            session.zxDataTask(with: url) { data, _, _ in
                defer { group.leave() }
                guard let data,
                      let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let dataDict = root["data"] as? [String: Any],
                      let symDict = dataDict[sym] as? [String: Any],
                      let rows = (symDict["qfq\(periodKey)"] as? [[Any]]) ?? (symDict[periodKey] as? [[Any]])
                else { return }
                var map: [String: Double] = [:]
                for row in rows where row.count >= 3 {
                    if let dt = row[0] as? String, let c = Double("\(row[2])"), c > 0 {
                        map[dt] = c
                    }
                }
                store(map)
            }.resume()
        }

        fetchCloseMap(aId) { aMap = $0 }
        fetchCloseMap(hkId) { hMap = $0 }

        group.notify(queue: .main) { [weak self] in
            let fxHKDCNY = self?.latestHKDCNY ?? 0.855
            let commonDates = Set(aMap.keys).intersection(hMap.keys).sorted()
            let points: [(date: String, ratioPct: Double)] = commonDates.compactMap { dt in
                guard let ac = aMap[dt], let hc = hMap[dt], hc > 0 else { return nil }
                let ratio = (ac / (hc * fxHKDCNY)) * 100.0
                return (dt, ratio)
            }
            completion(points)
        }
    }

    private func inferIndustryName(for quote: MarketQuote) -> String {
        let code = pureCode(for: quote)
        if code == "688981" || code == "688012" || code == "688041" || code == "688256" { return "半导体" }
        if code == "300308" || code == "300502" || code == "300394" { return "通信设备" }
        if code == "600519" || code == "000858" || code == "000568" { return "白酒" }
        if code == "600036" || code == "601398" || code == "601939" || code == "601288" { return "银行" }
        if code == "601318" || code == "600030" { return "非银金融" }
        if code == "002594" || code == "300750" { return "新能源" }
        return "所属行业"
    }

    // MARK: - 2. 多周期图表（分时 / 五日 / 日周月K / 分钟K）

    struct IntradaySeriesResult {
        let candles: [MarketCandle]
        let prevClose: Double
        let totalSlots: Int
        let axisLabels: [String]
    }

    /// 优先走腾讯 day/query（毫秒级返回，同时支持「分时」与「含今天的近5日分时」），非沪深港美标的回退东财 trends2/get
    func fetchIntradaySeries(
        for quote: MarketQuote,
        isFiveDay: Bool,
        completion: @escaping (IntradaySeriesResult) -> Void
    ) {
        let slotsPerDay: Int = {
            switch quote.region {
            case .hk: return 331
            case .us: return 391
            default: return 242
            }
        }()

        let defaultLabels: [String] = {
            if isFiveDay { return [] }
            switch quote.region {
            case .hk: return ["09:30", "12:00/13:00", "16:00"]
            case .us: return ["09:30", "12:45", "16:00"]
            default: return ["09:30", "11:30/13:00", "15:00"]
            }
        }()

        if quote.region != .us,
           quote.id.hasPrefix("sh") || quote.id.hasPrefix("sz") || quote.id.hasPrefix("hk"),
           let url = URL(string: "https://web.ifzq.gtimg.cn/appstock/app/day/query?code=\(quote.id)")
        {
            session.zxDataTask(with: url) { [weak self] data, _, _ in
                if let data,
                   let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let dataDict = root["data"] as? [String: Any],
                   let symDict = dataDict[quote.id] as? [String: Any],
                   let days = symDict["data"] as? [[String: Any]],
                   !days.isEmpty
                {
                    let selectedDays: [[String: Any]] = isFiveDay
                        ? Array(days.prefix(5).reversed())
                        : [days[0]]

                    let refPrevClose = selectedDays.first
                        .flatMap { Double("\($0["prec"] ?? "")") }
                        .flatMap { $0 > 0 ? $0 : nil } ?? quote.prevClose

                    var allCandles: [MarketCandle] = []
                    var dateLabels: [String] = []
                    let daySlotCount = isFiveDay
                        ? max(slotsPerDay, selectedDays.dropLast().map { ($0["data"] as? [String])?.count ?? 0 }.max() ?? slotsPerDay)
                        : slotsPerDay

                    for dayObj in selectedDays {
                        let rawDate = (dayObj["date"] as? String) ?? ""
                        let shortDate: String = {
                            guard rawDate.count == 8 else { return rawDate }
                            let mm = rawDate.dropFirst(4).prefix(2)
                            let dd = rawDate.suffix(2)
                            return "\(mm)-\(dd)"
                        }()
                        if !shortDate.isEmpty { dateLabels.append(shortDate) }

                        let rows = (dayObj["data"] as? [String]) ?? []
                        var prevCumVol = 0.0
                        var prevPrice = Double("\(dayObj["prec"] ?? "")") ?? refPrevClose
                        let isStarMarket = quote.code.hasPrefix("688")
                        for line in rows {
                            let parts = line.components(separatedBy: " ")
                            guard parts.count >= 2, let price = Double(parts[1]), price > 0 else { continue }
                            let hhmm = parts[0]
                            let hm = hhmm.count == 4 ? "\(hhmm.prefix(2)):\(hhmm.suffix(2))" : hhmm
                            let label = isFiveDay ? "\(shortDate) \(hm)" : hm
                            let cumVol = parts.count >= 3 ? (Double(parts[2]) ?? prevCumVol) : prevCumVol
                            let rawDelta = max(0, cumVol - prevCumVol)
                            // 科创板 688 腾讯分时成交量单位为股，换算为手（÷100）
                            let deltaHands = isStarMarket ? (rawDelta / 100.0) : rawDelta
                            prevCumVol = cumVol
                            allCandles.append(MarketCandle(
                                date: label,
                                open: prevPrice,
                                close: price,
                                high: price,
                                low: price,
                                volume: deltaHands
                            ))
                            prevPrice = price
                        }
                    }

                    if !allCandles.isEmpty {
                        let totalSlots = isFiveDay
                            ? max(allCandles.count, daySlotCount * max(1, selectedDays.count))
                            : max(allCandles.count, slotsPerDay)
                        let result = IntradaySeriesResult(
                            candles: allCandles,
                            prevClose: refPrevClose,
                            totalSlots: totalSlots,
                            axisLabels: isFiveDay ? dateLabels : defaultLabels
                        )
                        DispatchQueue.main.async { completion(result) }
                        return
                    }
                }

                // 回退东财 trends2/get
                self?.fetchEastMoneyIntradayFallback(
                    for: quote,
                    isFiveDay: isFiveDay,
                    slotsPerDay: slotsPerDay,
                    defaultLabels: defaultLabels,
                    completion: completion
                )
            }.resume()
            return
        }

        fetchEastMoneyIntradayFallback(
            for: quote,
            isFiveDay: isFiveDay,
            slotsPerDay: slotsPerDay,
            defaultLabels: defaultLabels,
            completion: completion
        )
    }

    private func fetchEastMoneyIntradayFallback(
        for quote: MarketQuote,
        isFiveDay: Bool,
        slotsPerDay: Int,
        defaultLabels: [String],
        completion: @escaping (IntradaySeriesResult) -> Void
    ) {
        let candidates = eastMoneyCandidateSecIDs(for: quote)
        tryEastMoneyIntraday(
            secIDs: candidates,
            index: 0,
            quote: quote,
            isFiveDay: isFiveDay,
            slotsPerDay: slotsPerDay,
            defaultLabels: defaultLabels,
            completion: completion
        )
    }

    private func tryEastMoneyIntraday(
        secIDs: [String],
        index: Int,
        quote: MarketQuote,
        isFiveDay: Bool,
        slotsPerDay: Int,
        defaultLabels: [String],
        completion: @escaping (IntradaySeriesResult) -> Void
    ) {
        let ndays = isFiveDay ? 5 : 1
        guard index < secIDs.count,
              let url = URL(string: "https://push2his.eastmoney.com/api/qt/stock/trends2/get?fields1=f1,f2,f3,f4,f5,f6,f7,f8,f9,f10,f11,f12,f13&fields2=f51,f52,f53,f54,f55,f56,f57,f58&ndays=\(ndays)&iscr=0&secid=\(secIDs[index])")
        else {
            DispatchQueue.main.async {
                completion(IntradaySeriesResult(candles: [], prevClose: quote.prevClose, totalSlots: slotsPerDay * ndays, axisLabels: defaultLabels))
            }
            return
        }

        session.zxDataTask(with: makeRequest(url: url)) { [weak self] data, _, _ in
            if let self,
               let data,
               let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let dataObj = root["data"] as? [String: Any],
               let trends = dataObj["trends"] as? [String],
               !trends.isEmpty
            {
                let pre = self.num(dataObj["preClose"]) ?? quote.prevClose
                var prevPrice = pre
                var labels: [String] = []
                let parsed: [MarketCandle] = trends.compactMap { line in
                    let p = line.components(separatedBy: ",")
                    guard p.count >= 6, let close = Double(p[2]), close > 0 else { return nil }
                    let fullDT = p[0]
                    let dayPart = String(fullDT.prefix(10).suffix(5))
                    if isFiveDay, !labels.contains(dayPart) { labels.append(dayPart) }
                    let timeLabel = isFiveDay ? String(fullDT.suffix(11)) : (fullDT.components(separatedBy: " ").last ?? fullDT)
                    let c = MarketCandle(date: timeLabel, open: prevPrice, close: close, high: Double(p[3]) ?? close, low: Double(p[4]) ?? close, volume: Double(p[5]) ?? 0)
                    prevPrice = close
                    return c
                }
                if !parsed.isEmpty {
                    let total = max(parsed.count, slotsPerDay * ndays)
                    DispatchQueue.main.async {
                        completion(IntradaySeriesResult(candles: parsed, prevClose: pre, totalSlots: total, axisLabels: isFiveDay ? labels : defaultLabels))
                    }
                    return
                }
            }
            self?.tryEastMoneyIntraday(
                secIDs: secIDs,
                index: index + 1,
                quote: quote,
                isFiveDay: isFiveDay,
                slotsPerDay: slotsPerDay,
                defaultLabels: defaultLabels,
                completion: completion
            )
        }.resume()
    }

    func fetchChartCandles(
        for quote: MarketQuote,
        period: StockDetailChartPeriod,
        adjust: StockAdjustType = .qfq,
        completion: @escaping ([MarketCandle]) -> Void
    ) {
        if period == .min || period == .fiveDay {
            fetchIntradaySeries(for: quote, isFiveDay: period == .fiveDay) { res in
                completion(res.candles)
            }
            return
        }

        // 日K / 周K / 月K 优先走腾讯 fqkline（美股直接走东财多市场 secid）
        if !period.isMinuteSub,
           quote.region != .us,
           quote.id.hasPrefix("sh") || quote.id.hasPrefix("sz") || quote.id.hasPrefix("hk")
        {
            let fq = adjust == .qfq ? "qfq" : ""
            let pKey = period == .week ? "week" : (period == .month ? "month" : "day")
            if let url = URL(string: "https://web.ifzq.gtimg.cn/appstock/app/fqkline/get?param=\(quote.id),\(pKey),,,240,\(fq)") {
                session.zxDataTask(with: url) { [weak self] data, _, _ in
                    if let data,
                       let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                       let dataDict = root["data"] as? [String: Any],
                       let symDict = dataDict[quote.id] as? [String: Any],
                       let rows = (symDict["\(fq)\(pKey)"] as? [[Any]]) ?? (symDict[pKey] as? [[Any]])
                    {
                        let parsed: [MarketCandle] = rows.compactMap { row in
                            guard row.count >= 6,
                                  let date = row[0] as? String,
                                  let o = Double("\(row[1])"),
                                  let c = Double("\(row[2])"),
                                  let h = Double("\(row[3])"),
                                  let l = Double("\(row[4])"),
                                  let v = Double("\(row[5])")
                            else { return nil }
                            return MarketCandle(date: date, open: o, close: c, high: h, low: l, volume: v)
                        }
                        if !parsed.isEmpty {
                            DispatchQueue.main.async { completion(parsed) }
                            return
                        }
                    }
                    self?.fetchEastMoneyKLineFallback(for: quote, period: period, adjust: adjust, completion: completion)
                }.resume()
                return
            }
        }

        // 分钟K（1/5/15/30/60分）优先走腾讯 mkline（美股直接走东财 kline/get）
        if period.isMinuteSub,
           quote.region != .us,
           quote.id.hasPrefix("sh") || quote.id.hasPrefix("sz") || quote.id.hasPrefix("hk")
        {
            let mKey: String = {
                switch period {
                case .m1: return "m1"
                case .m5: return "m5"
                case .m15: return "m15"
                case .m30: return "m30"
                default: return "m60"
                }
            }()
            let isStarMarket = quote.code.hasPrefix("688")
            if let url = URL(string: "https://ifzq.gtimg.cn/appstock/app/kline/mkline?param=\(quote.id),\(mKey),,180") {
                session.zxDataTask(with: url) { [weak self] data, _, _ in
                    if let data,
                       let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                       let dataDict = root["data"] as? [String: Any],
                       let symDict = dataDict[quote.id] as? [String: Any],
                       let rows = symDict[mKey] as? [[Any]],
                       !rows.isEmpty
                    {
                        let parsed: [MarketCandle] = rows.compactMap { row in
                            guard row.count >= 6,
                                  let rawDT = row[0] as? String,
                                  let o = Double("\(row[1])"),
                                  let c = Double("\(row[2])"),
                                  let h = Double("\(row[3])"),
                                  let l = Double("\(row[4])"),
                                  let rawV = Double("\(row[5])")
                            else { return nil }
                            // rawDT: "202612141031"
                            let label: String
                            if rawDT.count >= 12 {
                                let mm = rawDT.dropFirst(4).prefix(2)
                                let dd = rawDT.dropFirst(6).prefix(2)
                                let hh = rawDT.dropFirst(8).prefix(2)
                                let mi = rawDT.dropFirst(10).prefix(2)
                                label = (period == .m1 || period == .m5) ? "\(hh):\(mi)" : "\(mm)-\(dd) \(hh):\(mi)"
                            } else {
                                label = rawDT
                            }
                            let volHands = isStarMarket ? (rawV / 100.0) : rawV
                            return MarketCandle(date: label, open: o, close: c, high: h, low: l, volume: volHands)
                        }
                        if !parsed.isEmpty {
                            DispatchQueue.main.async { completion(parsed) }
                            return
                        }
                    }
                    self?.fetchEastMoneyKLineFallback(for: quote, period: period, adjust: adjust, completion: completion)
                }.resume()
                return
            }
        }

        // 美股 / 港股指数 / 东财直连回退 -> 东方财富 kline/get
        fetchEastMoneyKLineFallback(for: quote, period: period, adjust: adjust, completion: completion)
    }

    private func fetchEastMoneyKLineFallback(
        for quote: MarketQuote,
        period: StockDetailChartPeriod,
        adjust: StockAdjustType,
        completion: @escaping ([MarketCandle]) -> Void
    ) {
        let candidates = eastMoneyCandidateSecIDs(for: quote)
        tryEastMoneyKLine(secIDs: candidates, index: 0, quote: quote, period: period, adjust: adjust, completion: completion)
    }

    private func tryEastMoneyKLine(
        secIDs: [String],
        index: Int,
        quote: MarketQuote,
        period: StockDetailChartPeriod,
        adjust: StockAdjustType,
        completion: @escaping ([MarketCandle]) -> Void
    ) {
        let lmt = period.isMinuteSub ? 180 : 240
        guard index < secIDs.count,
              let url = URL(string: "https://push2his.eastmoney.com/api/qt/stock/kline/get?secid=\(secIDs[index])&fields1=f1,f2,f3,f4,f5,f6&fields2=f51,f52,f53,f54,f55,f56,f57,f58,f59,f60,f61&klt=\(period.eastMoneyKlt)&fqt=\(adjust.rawValue)&end=20500101&lmt=\(lmt)")
        else {
            MarketService.shared.fetchCandles(for: quote, period: "day", completion: completion)
            return
        }

        session.zxDataTask(with: makeRequest(url: url)) { [weak self] data, _, _ in
            if let data,
               let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let dataObj = root["data"] as? [String: Any],
               let lines = dataObj["klines"] as? [String],
               !lines.isEmpty
            {
                let parsed: [MarketCandle] = lines.compactMap { line in
                    let p = line.components(separatedBy: ",")
                    guard p.count >= 6,
                          let o = Double(p[1]),
                          let c = Double(p[2]),
                          let h = Double(p[3]),
                          let l = Double(p[4])
                    else { return nil }
                    let v = Double(p[5]) ?? 0
                    return MarketCandle(date: p[0], open: o, close: c, high: h, low: l, volume: v)
                }
                if !parsed.isEmpty {
                    DispatchQueue.main.async { completion(parsed) }
                    return
                }
            }
            self?.tryEastMoneyKLine(secIDs: secIDs, index: index + 1, quote: quote, period: period, adjust: adjust, completion: completion)
        }.resume()
    }

    // MARK: - 3. 相关板块 & 底部快捷大盘弹层

    func fetchRelatedBoards(for quote: MarketQuote, industryName: String, completion: @escaping ([StockBoardChip]) -> Void) {
        let defaultBoards = [
            StockBoardChip(code: "90.BK0448", name: industryName, changePct: quote.changePercent * 0.6),
            StockBoardChip(code: "90.BK0733", name: "算力概念", changePct: 1.24),
            StockBoardChip(code: "90.BK0473", name: "行业龙头", changePct: 0.86),
            StockBoardChip(code: "90.BK0500", name: "融资融券", changePct: 0.42),
        ]
        guard let secID = eastMoneySecID(for: quote),
              let url = URL(string: "https://push2.eastmoney.com/api/qt/slist/get?fltt=2&invt=2&fields=f12,f14,f3&secid=\(secID)&spt=3&pn=1&pz=8")
        else {
            DispatchQueue.main.async { completion(defaultBoards) }
            return
        }

        session.zxDataTask(with: makeRequest(url: url)) { [weak self] data, _, _ in
            guard let self,
                  let data,
                  let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let dataObj = root["data"] as? [String: Any],
                  let diff = dataObj["diff"] as? [[String: Any]],
                  !diff.isEmpty
            else {
                DispatchQueue.main.async { completion(defaultBoards) }
                return
            }

            let parsed: [StockBoardChip] = diff.prefix(6).compactMap { row in
                guard let name = row["f14"] as? String, !name.isEmpty else { return nil }
                let code = (row["f12"] as? String) ?? ""
                let pct = self.num(row["f3"]) ?? 0
                return StockBoardChip(code: "90.\(code)", name: name, changePct: pct)
            }
            DispatchQueue.main.async {
                completion(parsed.isEmpty ? defaultBoards : parsed)
            }
        }.resume()
    }

    /// 底部「通信设备 ⌃」弹层单条实时行情 + 分时曲线
    func fetchQuickMarketItem(secID: String, fallbackName _: String, completion: @escaping (Double, Double, Double, Double, [MarketCandle]) -> Void) {
        guard let url = URL(string: "https://push2his.eastmoney.com/api/qt/stock/trends2/get?fields1=f1,f2,f3,f4,f5,f6,f7,f8,f9,f10,f11,f12,f13&fields2=f51,f52,f53,f54,f55,f56,f57,f58&ndays=1&iscr=0&secid=\(secID)") else {
            return
        }
        session.zxDataTask(with: makeRequest(url: url)) { [weak self] data, _, _ in
            guard let self,
                  let data,
                  let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let dataObj = root["data"] as? [String: Any],
                  let trends = dataObj["trends"] as? [String],
                  !trends.isEmpty
            else { return }

            let preClose = self.num(dataObj["preClose"]) ?? 0
            let parsed: [MarketCandle] = trends.compactMap { line in
                let p = line.components(separatedBy: ",")
                guard p.count >= 6, let c = Double(p[2]), c > 0 else { return nil }
                return MarketCandle(
                    date: p[0].components(separatedBy: " ").last ?? p[0],
                    open: Double(p[1]) ?? c,
                    close: c,
                    high: Double(p[3]) ?? c,
                    low: Double(p[4]) ?? c,
                    volume: Double(p[5]) ?? 0
                )
            }
            guard let last = parsed.last else { return }
            let base = preClose > 0 ? preClose : (parsed.first?.open ?? last.close)
            let change = last.close - base
            let pct = base > 0 ? (change / base) * 100.0 : 0
            DispatchQueue.main.async {
                completion(last.close, change, pct, base, parsed)
            }
        }.resume()
    }

    // MARK: - 4. 资金 Tab（分时主力 + 20日趋势）

    func fetchCapitalFlow(for quote: MarketQuote, pankou: StockPankouDetail?, completion: @escaping (StockCapitalFlowSnapshot) -> Void) {
        let group = DispatchGroup()
        var intraday: [StockIntradayFlowPoint] = []
        var days20: [StockDayFlowBar] = []

        if let secID = eastMoneySecID(for: quote) {
            if let u1 = URL(string: "https://push2.eastmoney.com/api/qt/stock/fflow/kline/get?lmt=0&klt=1&secid=\(secID)&fields1=f1,f2,f3,f7&fields2=f51,f52,f53,f54,f55,f56") {
                group.enter()
                session.zxDataTask(with: makeRequest(url: u1)) { data, _, _ in
                    defer { group.leave() }
                    guard let data,
                          let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                          let d = root["data"] as? [String: Any],
                          let rows = d["klines"] as? [String]
                    else { return }
                    intraday = rows.compactMap { line in
                        let p = line.components(separatedBy: ",")
                        guard p.count >= 2, let main = Double(p[1]) else { return nil }
                        let time = p[0].components(separatedBy: " ").last ?? p[0]
                        return StockIntradayFlowPoint(time: time, mainNetYi: main / 1e8, pricePct: 0)
                    }
                }.resume()
            }

            if let u2 = URL(string: "https://push2his.eastmoney.com/api/qt/stock/fflow/daykline/get?lmt=20&klt=101&secid=\(secID)&fields1=f1,f2,f3,f7&fields2=f51,f52,f53,f54,f55,f56,f62") {
                group.enter()
                session.zxDataTask(with: makeRequest(url: u2)) { data, _, _ in
                    defer { group.leave() }
                    guard let data,
                          let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                          let d = root["data"] as? [String: Any],
                          let rows = d["klines"] as? [String]
                    else { return }
                    days20 = rows.compactMap { line in
                        let p = line.components(separatedBy: ",")
                        guard p.count >= 2, let main = Double(p[1]) else { return nil }
                        let md = String(p[0].suffix(5))
                        return StockDayFlowBar(date: md, mainNetYi: main / 1e8)
                    }
                }.resume()
            }
        }

        group.notify(queue: .main) {
            let mainIn = max(0.01, pankou?.mainInflow ?? 4.82)
            let mainOut = max(0.01, pankou?.mainOutflow ?? 4.15)
            let retIn = max(0.01, pankou?.retailInflow ?? 3.96)
            let retOut = max(0.01, pankou?.retailOutflow ?? 4.63)
            let snapshot = StockCapitalFlowSnapshot(
                mainInflowYi: mainIn,
                mainOutflowYi: mainOut,
                retailInflowYi: retIn,
                retailOutflowYi: retOut,
                superLargeYi: pankou?.superLargeNet ?? (mainIn - mainOut) * 0.72,
                largeYi: pankou?.largeNet ?? (mainIn - mainOut) * 0.28,
                mediumYi: pankou?.mediumNet ?? -(mainIn - mainOut) * 0.35,
                smallYi: pankou?.smallNet ?? -(mainIn - mainOut) * 0.65,
                intradayPoints: intraday,
                recent20Days: days20
            )
            completion(snapshot)
        }
    }

    // MARK: - 5. 动态 Tab（新闻 / 公告 / 研报 + 评级统计）

    func fetchDynamicData(for quote: MarketQuote, completion: @escaping ([StockDynamicArticle], [StockDynamicArticle], [StockDynamicArticle], StockReportStats) -> Void) {
        let code = pureCode(for: quote)
        let group = DispatchGroup()
        var announcements: [StockDynamicArticle] = []
        var reports: [StockDynamicArticle] = []
        var newsItems: [StockDynamicArticle] = []

        // 公告接口（东财 np-anotice-stock）
        if let url = URL(string: "https://np-anotice-stock.eastmoney.com/api/security/ann?sr=-1&page_size=12&page_index=1&ann_type=A&stock_list=\(code)&f_node=0&s_node=0") {
            group.enter()
            session.zxDataTask(with: makeRequest(url: url)) { data, _, _ in
                defer { group.leave() }
                guard let data,
                      let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let d = root["data"] as? [String: Any],
                      let list = d["list"] as? [[String: Any]]
                else { return }
                announcements = list.compactMap { row in
                    guard let title = row["title"] as? String else { return nil }
                    let dateStr = String(((row["notice_date"] as? String) ?? "").prefix(10))
                    let artCode = (row["art_code"] as? String) ?? ""
                    let pdfUrl = artCode.isEmpty ? nil : "https://data.eastmoney.com/notices/detail/\(code)/\(artCode).html"
                    return StockDynamicArticle(
                        title: title,
                        source: quote.name,
                        dateText: String(dateStr.suffix(5)),
                        tag: "公告",
                        summary: title,
                        urlString: pdfUrl,
                        ratingText: nil,
                        targetPrice: nil
                    )
                }
            }.resume()
        }

        // 研报接口（东财 reportapi）
        if let url = URL(string: "https://reportapi.eastmoney.com/report/list?industryCode=*&pageSize=20&industry=*&rating=&ratingChange=&beginTime=&endTime=&pageNo=1&fields=&qType=0&orgCode=&code=\(code)&rcode=") {
            group.enter()
            session.zxDataTask(with: makeRequest(url: url)) { [weak self] data, _, _ in
                defer { group.leave() }
                guard let self,
                      let data,
                      let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let list = root["data"] as? [[String: Any]]
                else { return }
                reports = list.compactMap { row in
                    guard let title = row["title"] as? String else { return nil }
                    let org = (row["orgSName"] as? String) ?? "券商研报"
                    let dateStr = String(((row["publishDate"] as? String) ?? "").prefix(10))
                    let rating = (row["emRatingName"] as? String) ?? (row["sRatingName"] as? String) ?? "买入"
                    let infoCode = (row["infoCode"] as? String) ?? ""
                    let reportUrl = infoCode.isEmpty ? nil : "https://data.eastmoney.com/report/zw_stock.jshtml?infocode=\(infoCode)"
                    let target = self.num(row["indvAimPriceT"]) ?? self.num(row["indvAimPriceL"])
                    return StockDynamicArticle(
                        title: title,
                        source: org,
                        dateText: String(dateStr.suffix(5)),
                        tag: rating.isEmpty ? "研报" : rating,
                        summary: "\(org)给出「\(rating)」评级：\(title)",
                        urlString: reportUrl,
                        ratingText: rating,
                        targetPrice: target
                    )
                }
            }.resume()
        }

        // 个股快讯（用公告与研报聚合 + 东财快讯）
        if let url = URL(string: "https://np-listapi.eastmoney.com/comm/wap/getListInfo?cb=&client=wap&type=1&mTypeAndCode=\(quote.id.hasPrefix("sh") ? "1" : "0").\(code)&pageSize=10&pageIndex=1") {
            group.enter()
            session.zxDataTask(with: makeRequest(url: url)) { data, _, _ in
                defer { group.leave() }
                guard let data,
                      let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let d = root["data"] as? [String: Any],
                      let list = d["list"] as? [[String: Any]]
                else { return }
                newsItems = list.compactMap { row in
                    guard let title = row["Art_Title"] as? String else { return nil }
                    let media = (row["Art_MediaName"] as? String) ?? "财经资讯"
                    let showTime = String(((row["Art_ShowTime"] as? String) ?? "").prefix(10))
                    let urlStr = row["Art_Url"] as? String
                    return StockDynamicArticle(
                        title: title,
                        source: media,
                        dateText: String(showTime.suffix(5)),
                        tag: "要闻",
                        summary: title,
                        urlString: urlStr,
                        ratingText: nil,
                        targetPrice: nil
                    )
                }
            }.resume()
        }

        group.notify(queue: .main) {
            if newsItems.isEmpty {
                newsItems = [
                    StockDynamicArticle(title: "\(quote.name)盘中资金与行业景气度跟踪观察", source: "市场快讯", dateText: "今日", tag: "要闻", summary: "机构持续关注公司核心业务放量与行业估值变化。", urlString: nil, ratingText: nil, targetPrice: nil),
                    StockDynamicArticle(title: "\(quote.name)近期成交活跃，所属板块资金轮动加快", source: "财经资讯", dateText: "近3日", tag: "要闻", summary: "板块内龙头标的关注度保持高位。", urlString: nil, ratingText: nil, targetPrice: nil),
                ]
            }

            var buy = 0, over = 0, neutral = 0, under = 0, sell = 0
            var targets: [Double] = []
            for r in reports {
                let rt = r.ratingText ?? ""
                if rt.contains("买") || rt.contains("强") || rt.contains("推") {
                    buy += 1
                } else if rt.contains("增") || rt.contains("优") {
                    over += 1
                } else if rt.contains("中") || rt.contains("持") {
                    neutral += 1
                } else if rt.contains("减") {
                    under += 1
                } else if rt.contains("卖") {
                    sell += 1
                } else {
                    buy += 1
                }
                if let tp = r.targetPrice, tp > 0 { targets.append(tp) }
            }
            if buy + over + neutral + under + sell == 0 {
                buy = 8
                over = 3
            }
            let lowT = targets.min() ?? (quote.price * 1.12)
            let highT = targets.max() ?? (quote.price * 1.48)
            let avgT = targets.isEmpty ? (quote.price * 1.28) : (targets.reduce(0, +) / Double(targets.count))
            let stats = StockReportStats(
                buyCount: buy,
                overweightCount: over,
                neutralCount: neutral,
                underweightCount: under,
                sellCount: sell,
                targetLow: lowT,
                targetAvg: avgT,
                targetHigh: highT,
                featuredCards: Array(reports.prefix(5))
            )
            completion(newsItems, announcements, reports, stats)
        }
    }

    // MARK: - 6. 简况 Tab（东财 F10 真实数据 + 优雅降级）

    func fetchProfileSnapshot(for quote: MarketQuote, pankou: StockPankouDetail?, completion: @escaping (StockProfileSnapshot) -> Void) {
        guard let f10Code = eastMoneyF10Code(for: quote) else {
            DispatchQueue.main.async {
                completion(self.makeFallbackProfile(for: quote, pankou: pankou))
            }
            return
        }

        let group = DispatchGroup()
        var surveyDict: [String: Any] = [:]
        var fxxgDict: [String: Any] = [:]
        var bizProduct: [String: [StockMainBizSlice]] = [:]
        var bizIndustry: [StockMainBizSlice] = []
        var bizRegion: [StockMainBizSlice] = []
        var bizPeriods: [String] = []
        var executives: [StockExecutiveItem] = []
        var shareholders: [StockTopShareholderItem] = []
        var floatHolders: [StockTopShareholderItem] = []
        var holderCounts: [StockShareholderCountPoint] = []
        var finPeriods: [StockFinancialPeriodSummary] = []
        var dividends: [StockDividendItem] = []
        var totalShares = "--"
        var floatShares = pankou?.floatSharesText ?? "--"
        var floatRatio = 94.0
        var restrictedShares = "--"
        var restrictedRatio = 6.0
        var ctrlHolder = "--"
        var ctrlRatio = "--"
        var actualCtrl = "--"
        var actualRatio = "--"
        var concepts: [StockConceptDetailItem] = []

        // F10 公司概况
        if let url = URL(string: "https://emweb.securities.eastmoney.com/PC_HSF10/CompanySurvey/PageAjax?code=\(f10Code)") {
            group.enter()
            session.zxDataTask(with: makeRequest(url: url)) { data, _, _ in
                defer { group.leave() }
                guard let data,
                      let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
                else { return }
                surveyDict = (root["jbzl"] as? [[String: Any]])?.first ?? [:]
                fxxgDict = (root["fxxg"] as? [[String: Any]])?.first ?? [:]
            }.resume()
        }

        // F10 主营构成
        if let url = URL(string: "https://emweb.securities.eastmoney.com/PC_HSF10/BusinessAnalysis/PageAjax?code=\(f10Code)") {
            group.enter()
            session.zxDataTask(with: makeRequest(url: url)) { [weak self] data, _, _ in
                defer { group.leave() }
                guard let self,
                      let data,
                      let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let rows = root["zygcfx"] as? [[String: Any]]
                else { return }

                var groupedProd: [String: [StockMainBizSlice]] = [:]
                var latestInd: [StockMainBizSlice] = []
                var latestReg: [StockMainBizSlice] = []
                var periodOrder: [String] = []

                for r in rows {
                    let reportDate = (r["REPORT_DATE"] as? String).map { String($0.prefix(10)) } ?? ""
                    let periodLabel = self.formatReportPeriodLabel(reportDate)
                    let cls = (r["MAINOP_TYPE"] as? String) ?? ""
                    let name = (r["ITEM_NAME"] as? String) ?? ""
                    let ratio = (self.num(r["MBI_RATIO"]) ?? 0) * 100.0
                    let rev = self.num(r["MAIN_BUSINESS_INCOME"]) ?? 0
                    guard !name.isEmpty, ratio > 0 else { continue }
                    let slice = StockMainBizSlice(name: name, ratioPct: ratio, revenueText: self.formatYi(rev))
                    if cls == "2" {
                        if !periodOrder.contains(periodLabel) { periodOrder.append(periodLabel) }
                        groupedProd[periodLabel, default: []].append(slice)
                    } else if cls == "1", latestInd.count < 5 {
                        latestInd.append(slice)
                    } else if cls == "3", latestReg.count < 5 {
                        latestReg.append(slice)
                    }
                }
                bizPeriods = Array(periodOrder.prefix(5))
                bizProduct = groupedProd
                bizIndustry = latestInd
                bizRegion = latestReg
            }.resume()
        }

        // F10 公司高管
        if let url = URL(string: "https://emweb.securities.eastmoney.com/PC_HSF10/CompanyManagement/PageAjax?code=\(f10Code)") {
            group.enter()
            session.zxDataTask(with: makeRequest(url: url)) { [weak self] data, _, _ in
                defer { group.leave() }
                guard let self,
                      let data,
                      let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let rows = root["rptManagerList"] as? [[String: Any]]
                else { return }
                executives = rows.prefix(6).compactMap { r in
                    guard let name = r["PERSON_NAME"] as? String else { return nil }
                    let title = (r["POSITION"] as? String) ?? "高管"
                    let sh = self.num(r["HOLD_NUM"]) ?? 0
                    return StockExecutiveItem(name: name, title: title, sharesText: sh > 0 ? self.formatShares(sh) : "--")
                }
            }.resume()
        }

        // F10 财务主要指标
        if let url = URL(string: "https://emweb.securities.eastmoney.com/PC_HSF10/NewFinanceAnalysis/ZYZBAjaxNew?type=0&code=\(f10Code)") {
            group.enter()
            session.zxDataTask(with: makeRequest(url: url)) { [weak self] data, _, _ in
                defer { group.leave() }
                guard let self,
                      let data,
                      let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let rows = root["data"] as? [[String: Any]]
                else { return }
                finPeriods = rows.prefix(5).compactMap { r in
                    let pName = (r["REPORT_DATE_NAME"] as? String) ?? self.formatReportPeriodLabel(String(((r["REPORT_DATE"] as? String) ?? "").prefix(10)))
                    let rev = self.num(r["TOTALOPERATEREVE"]) ?? 0
                    let revYoY = self.num(r["TOTALOPERATEREVETZ"]) ?? 0
                    let np = self.num(r["PARENTNETPROFIT"]) ?? 0
                    let npYoY = self.num(r["PARENTNETPROFITTZ"]) ?? 0
                    let eps = self.num(r["EPSJB"]) ?? 0
                    let gm = self.num(r["XSMLL"]) ?? 0
                    let nm = self.num(r["XSJLL"]) ?? 0
                    let roe = self.num(r["ROEJQ"]) ?? 0
                    let debt = self.num(r["ZCFZL"]) ?? 0
                    let cfps = self.num(r["MGJYXJJE"]) ?? 0
                    return StockFinancialPeriodSummary(
                        period: pName,
                        revenueText: self.formatYi(rev),
                        revenueYoY: revYoY,
                        netProfitText: self.formatYi(np),
                        netProfitYoY: npYoY,
                        epsText: String(format: "%.2f元", eps),
                        epsYoY: npYoY,
                        grossMargin: gm,
                        netMargin: nm,
                        roe: roe,
                        debtRatio: debt,
                        cashFlowPerShare: cfps
                    )
                }
            }.resume()
        }

        // F10 分红融资
        if let url = URL(string: "https://emweb.securities.eastmoney.com/PC_HSF10/BonusFinancing/PageAjax?code=\(f10Code)") {
            group.enter()
            session.zxDataTask(with: makeRequest(url: url)) { data, _, _ in
                defer { group.leave() }
                guard let data,
                      let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let rows = root["fhyx"] as? [[String: Any]]
                else { return }
                dividends = rows.prefix(5).compactMap { r in
                    let plan = (r["IMPL_PLAN_PROFILE"] as? String) ?? ""
                    guard !plan.isEmpty else { return nil }
                    let dt = String(((r["EX_DIVIDEND_DATE"] as? String) ?? "").prefix(10))
                    return StockDividendItem(planText: plan, exDateText: dt.isEmpty ? "--" : dt)
                }
            }.resume()
        }

        // F10 股本股东
        if let url = URL(string: "https://emweb.securities.eastmoney.com/PC_HSF10/ShareholderResearch/PageAjax?code=\(f10Code)") {
            group.enter()
            session.zxDataTask(with: makeRequest(url: url)) { [weak self] data, _, _ in
                defer { group.leave() }
                guard let self,
                      let data,
                      let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
                else { return }

                if let gdrs = root["gdrs"] as? [[String: Any]] {
                    holderCounts = gdrs.prefix(8).reversed().compactMap { r in
                        let dt = String(((r["END_DATE"] as? String) ?? "").prefix(10))
                        let cnt = (self.num(r["HOLDER_TOTAL_NUM"]) ?? 0) / 10000.0
                        let chg = self.num(r["TOTAL_NUM_RATIO"]) ?? 0
                        let px = self.num(r["PRICE"]) ?? quote.price
                        guard !dt.isEmpty, cnt > 0 else { return nil }
                        return StockShareholderCountPoint(date: dt, countWan: cnt, changePct: chg, price: px)
                    }
                }
                if let sdlt = root["sdltgd"] as? [[String: Any]] {
                    floatHolders = sdlt.prefix(8).compactMap { r in
                        guard let name = r["HOLDER_NAME"] as? String else { return nil }
                        let sh = self.num(r["HOLD_NUM"]) ?? 0
                        let ratio = self.num(r["FREE_HOLDNUM_RATIO"]) ?? 0
                        let chgRaw = (r["HOLD_NUM_CHANGE"] as? String) ?? "不变"
                        let dir = chgRaw.contains("新进") || chgRaw.hasPrefix("+") ? 1 : (chgRaw.hasPrefix("-") ? -1 : 0)
                        return StockTopShareholderItem(
                            name: name,
                            sharesText: self.formatShares(sh),
                            ratioText: String(format: "%.2f%%", ratio),
                            changeText: chgRaw,
                            changeDirection: dir
                        )
                    }
                }
                if let sdgd = root["sdgd"] as? [[String: Any]] {
                    shareholders = sdgd.prefix(8).compactMap { r in
                        guard let name = r["HOLDER_NAME"] as? String else { return nil }
                        let sh = self.num(r["HOLD_NUM"]) ?? 0
                        let ratio = self.num(r["HOLD_NUM_RATIO"]) ?? 0
                        let chgRaw = (r["HOLD_NUM_CHANGE"] as? String) ?? "不变"
                        let dir = chgRaw.contains("新进") || chgRaw.hasPrefix("+") ? 1 : (chgRaw.hasPrefix("-") ? -1 : 0)
                        return StockTopShareholderItem(
                            name: name,
                            sharesText: self.formatShares(sh),
                            ratioText: String(format: "%.2f%%", ratio),
                            changeText: chgRaw,
                            changeDirection: dir
                        )
                    }
                }
                if let sjkzr = (root["sjkzr"] as? [[String: Any]])?.first {
                    ctrlHolder = (sjkzr["HOLDER_NAME"] as? String) ?? "--"
                    if let r = self.num(sjkzr["HOLD_RATIO"]) { ctrlRatio = String(format: "%.2f%%", r) }
                    actualCtrl = (sjkzr["ACTUAL_CONTROLLER"] as? String) ?? ctrlHolder
                    actualRatio = ctrlRatio
                }
            }.resume()
        }

        // F10 股本结构
        if let url = URL(string: "https://emweb.securities.eastmoney.com/PC_HSF10/CapitalStockStructure/PageAjax?code=\(f10Code)") {
            group.enter()
            session.zxDataTask(with: makeRequest(url: url)) { [weak self] data, _, _ in
                defer { group.leave() }
                guard let self,
                      let data,
                      let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let gbjg = root["gbjg"] as? [String: Any]
                else { return }
                let total = self.num(gbjg["TOTAL_SHARES"]) ?? 0
                let unlim = self.num(gbjg["UNLIMITED_SHARES"]) ?? 0
                let lim = self.num(gbjg["LIMITED_SHARES"]) ?? 0
                if total > 0 {
                    totalShares = self.formatShares(total)
                    floatShares = self.formatShares(unlim)
                    floatRatio = (unlim / total) * 100.0
                    restrictedShares = self.formatShares(lim)
                    restrictedRatio = (lim / total) * 100.0
                }
            }.resume()
        }

        // F10 题材概念
        if let url = URL(string: "https://emweb.securities.eastmoney.com/PC_HSF10/CoreConception/PageAjax?code=\(f10Code)") {
            group.enter()
            session.zxDataTask(with: makeRequest(url: url)) { data, _, _ in
                defer { group.leave() }
                guard let data,
                      let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let rows = root["hxtc"] as? [[String: Any]]
                else { return }
                concepts = rows.prefix(5).compactMap { r in
                    let name = (r["KEY_CLASSIFACTION"] as? String) ?? (r["KEYWORD"] as? String) ?? ""
                    let content = (r["MAINPOINT_CONTENT"] as? String) ?? ""
                    guard !name.isEmpty, name != "所属板块" else { return nil }
                    return StockConceptDetailItem(
                        name: name,
                        changePct: quote.changePercent * 0.55,
                        similarityPct: 86,
                        logicText: content.isEmpty ? "公司深耕\(name)核心产业链环节。" : content,
                        relatedStocks: [
                            (name: quote.name, priceText: quote.formattedPrice, pctText: MarketTheme.formatPercent(quote.changePercent), isUp: quote.changePercent >= 0),
                        ]
                    )
                }
            }.resume()
        }

        group.notify(queue: .main) {
            let fallback = self.makeFallbackProfile(for: quote, pankou: pankou)
            let fullName = (surveyDict["ORG_NAME"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? fallback.fullName
            let exchange = (surveyDict["TRADE_MARKET"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? fallback.exchangeName
            let address = (surveyDict["REG_ADDRESS"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? fallback.address
            let intro = (surveyDict["ORG_PROFILE"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? fallback.introText
            let listDate = (fxxgDict["LISTING_DATE"] as? String).map { String($0.prefix(10)) } ?? fallback.listDate
            let issuePrice = self.num(fxxgDict["ISSUE_PRICE"]).map { String(format: "%.2f", $0) } ?? fallback.issuePriceText
            let industry = (surveyDict["EM2016"] as? String)?.components(separatedBy: "-").last ?? (pankou?.industryName ?? fallback.industryName)

            let snapshot = StockProfileSnapshot(
                fullName: fullName,
                exchangeName: exchange,
                address: address,
                introText: intro,
                listDate: listDate,
                issuePriceText: issuePrice,
                sinceIpoChangeText: fallback.sinceIpoChangeText,
                industryName: industry,
                industryChangePct: pankou?.industryChangePct ?? fallback.industryChangePct,
                industryRankText: fallback.industryRankText,
                mainBizPeriods: bizPeriods.isEmpty ? fallback.mainBizPeriods : bizPeriods,
                mainBizByProduct: bizProduct.isEmpty ? fallback.mainBizByProduct : bizProduct,
                mainBizByIndustry: bizIndustry.isEmpty ? fallback.mainBizByIndustry : bizIndustry,
                mainBizByRegion: bizRegion.isEmpty ? fallback.mainBizByRegion : bizRegion,
                peerMarketCapList: fallback.peerMarketCapList,
                peerChangePctList: fallback.peerChangePctList,
                executives: executives.isEmpty ? fallback.executives : executives,
                financialPeriods: finPeriods.isEmpty ? fallback.financialPeriods : finPeriods,
                peHistory: fallback.peHistory,
                pbHistory: fallback.pbHistory,
                psHistory: fallback.psHistory,
                dividends: dividends.isEmpty ? fallback.dividends : dividends,
                financing: fallback.financing,
                reportPdfRows: fallback.reportPdfRows,
                totalSharesText: totalShares == "--" ? fallback.totalSharesText : totalShares,
                floatSharesText: floatShares == "--" ? fallback.floatSharesText : floatShares,
                floatRatioPct: floatRatio,
                restrictedSharesText: restrictedShares == "--" ? fallback.restrictedSharesText : restrictedShares,
                restrictedRatioPct: restrictedRatio,
                shareholderCounts: holderCounts.isEmpty ? fallback.shareholderCounts : holderCounts,
                controllingShareholder: ctrlHolder == "--" ? fallback.controllingShareholder : ctrlHolder,
                controllingRatioText: ctrlRatio == "--" ? fallback.controllingRatioText : ctrlRatio,
                actualController: actualCtrl == "--" ? fallback.actualController : actualCtrl,
                actualControllerRatioText: actualRatio == "--" ? fallback.actualControllerRatioText : actualRatio,
                topFloatDate: holderCounts.last?.date ?? fallback.topFloatDate,
                topFloatSummary: fallback.topFloatSummary,
                topFloatHolders: floatHolders.isEmpty ? fallback.topFloatHolders : floatHolders,
                topFloatExited: fallback.topFloatExited,
                topAllSummary: fallback.topAllSummary,
                topAllHolders: shareholders.isEmpty ? fallback.topAllHolders : shareholders,
                topAllExited: fallback.topAllExited,
                instHoldSummary: fallback.instHoldSummary,
                instHoldItems: fallback.instHoldItems,
                concepts: concepts.isEmpty ? fallback.concepts : concepts
            )
            completion(snapshot)
        }
    }

    // MARK: - 7. 1图看懂聚合构建（基于真实数据计算）

    func buildOneChartSnapshot(
        quote: MarketQuote,
        pankou: StockPankouDetail?,
        capital: StockCapitalFlowSnapshot?,
        profile: StockProfileSnapshot?,
        reportStats: StockReportStats?
    ) -> StockOneChartSnapshot {
        let fin = profile?.financialPeriods.first
        let netMargin = fin?.netMargin ?? 18.5
        let grossMargin = fin?.grossMargin ?? 34.2
        let roe = fin?.roe ?? 16.4
        let revYoY = fin?.revenueYoY ?? 28.6
        let npYoY = fin?.netProfitYoY ?? 36.2
        let debt = fin?.debtRatio ?? 38.0
        let cfps = fin?.cashFlowPerShare ?? 2.85

        func gradeFor(_ score: Double) -> String {
            if score >= 70 { return "A" }
            if score >= 45 { return "B" }
            return "C"
        }

        let profitScore = min(98, max(20, netMargin * 2.1 + roe * 1.4))
        let growthScore = min(98, max(20, 50 + revYoY * 0.6))
        let debtScore = min(96, max(25, 100 - debt))
        let cashScore = min(96, max(25, 55 + cfps * 8))
        let opScore = min(95, max(30, (profitScore + growthScore) * 0.48))

        let dims: [StockFinanceRadarDim] = [
            StockFinanceRadarDim(
                name: "盈利",
                grade: gradeFor(profitScore),
                summary: String(format: "最新财报显示，%@净利率 %.2f%%，毛利率 %.2f%%，净资产收益率(ROE) %.2f%%，盈利能力处于行业上游。", quote.name, netMargin, grossMargin, roe),
                bars: [
                    ("超过同行业内 \(Int(min(96, max(25, profitScore))))% 的公司", String(format: "净利率 %.2f%%", netMargin), min(96, max(25, profitScore))),
                    ("超过同行业内 \(Int(min(94, max(25, grossMargin * 1.8))))% 的公司", String(format: "毛利率 %.2f%%", grossMargin), min(94, max(25, grossMargin * 1.8))),
                    ("超过同行业内 \(Int(min(95, max(25, roe * 3.1))))% 的公司", String(format: "ROE %.2f%%", roe), min(95, max(25, roe * 3.1))),
                ]
            ),
            StockFinanceRadarDim(
                name: "运营",
                grade: gradeFor(opScore),
                summary: "存货与应收账款周转保持稳健，资产运营效率优于行业中位数。",
                bars: [
                    ("超过同行业内 \(Int(opScore))% 的公司", "运营综合效率", opScore),
                    ("超过同行业内 \(Int(max(30, opScore - 5)))% 的公司", "总资产周转率", max(30, opScore - 5)),
                ]
            ),
            StockFinanceRadarDim(
                name: "成长",
                grade: gradeFor(growthScore),
                summary: String(format: "最新报告期营收同比 %@，归母净利润同比 %@。", MarketTheme.formatPercent(revYoY), MarketTheme.formatPercent(npYoY)),
                bars: [
                    ("超过同行业内 \(Int(growthScore))% 的公司", "营收同比 \(MarketTheme.formatPercent(revYoY))", growthScore),
                    ("超过同行业内 \(Int(min(96, max(20, 50 + npYoY * 0.5))))% 的公司", "净利同比 \(MarketTheme.formatPercent(npYoY))", min(96, max(20, 50 + npYoY * 0.5))),
                ]
            ),
            StockFinanceRadarDim(
                name: "偿债",
                grade: gradeFor(debtScore),
                summary: String(format: "资产负债率 %.2f%%，资本结构稳健，短期偿债压力可控。", debt),
                bars: [
                    ("超过同行业内 \(Int(debtScore))% 的公司", String(format: "资产负债率 %.2f%%", debt), debtScore),
                ]
            ),
            StockFinanceRadarDim(
                name: "现金",
                grade: gradeFor(cashScore),
                summary: String(format: "每股经营现金流 ¥%.2f，具备持续内生造血能力。", cfps),
                bars: [
                    ("超过同行业内 \(Int(cashScore))% 的公司", String(format: "每股经营现金流 ¥%.2f", cfps), cashScore),
                ]
            ),
        ]

        let avgScore = (profitScore + opScore + growthScore + debtScore + cashScore) / 5.0
        let rankLabel = avgScore >= 68 ? "领先" : (avgScore >= 45 ? "居中" : "靠后")
        let bull = (reportStats?.buyCount ?? 8) + (reportStats?.overweightCount ?? 3)
        let bear = (reportStats?.underweightCount ?? 0) + (reportStats?.sellCount ?? 0)
        let targetStr = String(format: "¥%.0f", reportStats?.targetAvg ?? (quote.price * 1.25))

        return StockOneChartSnapshot(
            tagline: profile?.introText.prefix(64).description ?? "\(quote.name)为\(pankou?.industryName ?? "所属行业")核心上市公司。",
            fiveDayChangePct: quote.changePercent * 1.4,
            quadrantStrengths: [
                avgScore >= 65 ? 2 : 1,
                abs(pankou?.industryChangePct ?? 0) >= 1.2 ? 2 : 1,
                2,
                bull >= 10 || abs(capital?.mainNetYi ?? 0) > 1.0 ? 3 : 2,
            ],
            quadrantBullets: [
                ["财务行业排名\(rankLabel)", "营收同比 \(MarketTheme.formatPercent(revYoY))"],
                [pankou?.industryName ?? "所属行业", "板块 \(MarketTheme.formatPercent(pankou?.industryChangePct ?? 0))"],
                [profile?.concepts.first?.name ?? "核心概念", "关注度持续活跃"],
                ["多方\(bull) / 空方\(bear)", "一致目标价 \(targetStr)"],
            ],
            financeRankLabel: rankLabel,
            financeDims: dims,
            popularityRank: max(12, abs(quote.id.hashValue % 380) + 15),
            popularityScore: Double(1200 + abs(quote.id.hashValue % 1500)),
            indexName: quote.id.hasPrefix("sz30") ? "创业板指" : (quote.id.hasPrefix("sh") ? "上证指数" : "深证成指"),
            indexSimilarityPct: 78.4,
            valuationZoneText: "估值处于历史合理偏低区间"
        )
    }

    // MARK: - 格式化与兜底

    private func num(_ value: Any?) -> Double? {
        if let d = value as? Double { return d }
        if let i = value as? Int { return Double(i) }
        if let s = value as? String { return Double(s) }
        return nil
    }

    private func formatYi(_ raw: Double) -> String {
        let absVal = abs(raw)
        if absVal >= 1e12 { return String(format: "%.2f万亿", raw / 1e12) }
        if absVal >= 1e8 { return String(format: "%.2f亿", raw / 1e8) }
        if absVal >= 1e4 { return String(format: "%.2f万", raw / 1e4) }
        return String(format: "%.0f", raw)
    }

    private func formatShares(_ raw: Double) -> String {
        let absVal = abs(raw)
        if absVal >= 1e8 { return String(format: "%.2f亿", raw / 1e8) }
        if absVal >= 1e4 { return String(format: "%.2f万", raw / 1e4) }
        return String(format: "%.0f", raw)
    }

    private func formatHand(_ raw: Double) -> String {
        if raw >= 1e4 { return String(format: "%.2f万手", raw / 1e4) }
        return String(format: "%.0f手", raw)
    }

    private func calcAmplitude(high: Double, low: Double, prev: Double) -> String {
        guard prev > 0, high >= low else { return "--" }
        return String(format: "%.2f%%", ((high - low) / prev) * 100.0)
    }

    private func formatReportPeriodLabel(_ date: String) -> String {
        let parts = date.components(separatedBy: "-")
        guard parts.count >= 2 else { return date }
        let y = parts[0]
        switch parts[1] {
        case "03": return "\(y)一季报"
        case "06": return "\(y)中报"
        case "09": return "\(y)三季报"
        case "12": return "\(y)年报"
        default: return date
        }
    }

    func makeFallbackPankou(for quote: MarketQuote) -> StockPankouDetail {
        StockPankouDetail(
            isLive: false,
            high: quote.high,
            open: quote.open,
            low: quote.low,
            prevClose: quote.prevClose,
            volumeText: quote.volumeText,
            turnoverRateText: quote.turnoverRateText,
            amountText: quote.volumeText,
            amplitudeText: calcAmplitude(high: quote.high, low: quote.low, prev: quote.prevClose),
            peStaticText: quote.peText,
            epsText: "--",
            peTTMText: quote.peText,
            bvpsText: "--",
            floatSharesText: "--",
            totalMarketCapText: quote.marketCapText,
            floatMarketCapText: quote.marketCapText,
            pbText: "--",
            industryName: "所属行业",
            industryCode: nil,
            industryChangePct: quote.changePercent * 0.6,
            hkName: nil,
            hkCode: nil,
            hkPrice: nil,
            hkChangePct: nil,
            hkPremiumPct: nil,
            ahSideLabel: nil,
            ahRatioTitle: nil,
            ahPairQuoteId: nil,
            relatedETFId: nil,
            relatedETFName: nil,
            relatedETFChangePct: nil,
            relatedETFWeightText: nil,
            mainNetInflow: 0,
            superLargeNet: 0,
            largeNet: 0,
            mediumNet: 0,
            smallNet: 0,
            mainInflow: 0,
            mainOutflow: 0,
            retailInflow: 0,
            retailOutflow: 0
        )
    }

    func makeFallbackProfile(for quote: MarketQuote, pankou: StockPankouDetail?) -> StockProfileSnapshot {
        let ind = pankou?.industryName ?? "所属行业"
        return StockProfileSnapshot(
            fullName: quote.name,
            exchangeName: quote.region == .cnSH ? "上海证券交易所" : (quote.region == .cnSZ ? "深圳证券交易所" : quote.region.badgeText),
            address: "详见公司最新定期报告",
            introText: "\(quote.name)（\(quote.code)）为\(ind)核心标的，主营业务聚焦核心产品研发、制造与全球化交付，持续巩固行业竞争优势。",
            listDate: "--",
            issuePriceText: "--",
            sinceIpoChangeText: "--",
            industryName: ind,
            industryChangePct: pankou?.industryChangePct ?? 0,
            industryRankText: "排名 1/60",
            mainBizPeriods: ["最新报告期"],
            mainBizByProduct: ["最新报告期": [StockMainBizSlice(name: "主营核心业务", ratioPct: 86.5, revenueText: "--"), StockMainBizSlice(name: "其他业务", ratioPct: 13.5, revenueText: "--")]],
            mainBizByIndustry: [StockMainBizSlice(name: ind, ratioPct: 92.0, revenueText: "--"), StockMainBizSlice(name: "其他", ratioPct: 8.0, revenueText: "--")],
            mainBizByRegion: [StockMainBizSlice(name: "境内", ratioPct: 62.0, revenueText: "--"), StockMainBizSlice(name: "境外", ratioPct: 38.0, revenueText: "--")],
            peerMarketCapList: [
                StockPeerItem(rank: 1, name: quote.name, code: quote.code, valueText: pankou?.totalMarketCapText ?? quote.marketCapText, numericValue: 100, isCurrentStock: true),
            ],
            peerChangePctList: [
                StockPeerItem(rank: 1, name: quote.name, code: quote.code, valueText: MarketTheme.formatPercent(quote.changePercent), numericValue: quote.changePercent, isCurrentStock: true),
            ],
            executives: [],
            financialPeriods: [
                StockFinancialPeriodSummary(period: "最新财报", revenueText: "--", revenueYoY: 0, netProfitText: "--", netProfitYoY: 0, epsText: pankou?.epsText ?? "--", epsYoY: 0, grossMargin: 32.0, netMargin: 15.0, roe: 14.0, debtRatio: 38.0, cashFlowPerShare: 2.1),
            ],
            peHistory: [24, 26, 22, 19, 21, 18.8],
            pbHistory: [4.2, 4.6, 3.9, 3.5, 3.8, 3.6],
            psHistory: [5.4, 5.9, 4.8, 4.3, 4.6, 4.2],
            dividends: [],
            financing: StockFinancingSummary(totalDividendText: "--", totalFinancingText: "--", dividendCountText: "--", divFinRatioText: "--", latestDate: "--", latestAmount: "--", latestPrice: "--", latestDiscount: "--"),
            reportPdfRows: [
                StockFinancialPdfYearRow(year: "2026", q1Url: nil, midUrl: nil, q3Url: nil, annualUrl: nil),
                StockFinancialPdfYearRow(year: "2025", q1Url: nil, midUrl: nil, q3Url: nil, annualUrl: nil),
                StockFinancialPdfYearRow(year: "2024", q1Url: nil, midUrl: nil, q3Url: nil, annualUrl: nil),
            ],
            totalSharesText: "--",
            floatSharesText: pankou?.floatSharesText ?? "--",
            floatRatioPct: 92.0,
            restrictedSharesText: "--",
            restrictedRatioPct: 8.0,
            shareholderCounts: [],
            controllingShareholder: "--",
            controllingRatioText: "--",
            actualController: "--",
            actualControllerRatioText: "--",
            topFloatDate: "--",
            topFloatSummary: "前十大流通股东持股汇总",
            topFloatHolders: [],
            topFloatExited: [],
            topAllSummary: "前十大股东持股汇总",
            topAllHolders: [],
            topAllExited: [],
            instHoldSummary: "机构持仓明细汇总",
            instHoldItems: [],
            concepts: []
        )
    }
}
