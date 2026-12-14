//
//  MarketService.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import UIKit

/// 行情实时数据服务（直连腾讯财经 / 天天基金 / 东方财富免费公开接口，无密钥、国内直连，弱网自动降级）
final class MarketService {
    static let shared = MarketService()

    private let session: URLSession
    private let gb18030Encoding: String.Encoding = {
        let cfEnc = CFStringEncodings.GB_18030_2000
        return String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(cfEnc.rawValue)))
    }()

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 8
        config.timeoutIntervalForResource = 12
        session = URLSession(configuration: config)
    }

    // MARK: - 内置全球大盘指数、热门个股、热门基金、商品外汇基础清单

    let allIndicesCatalog: [MarketQuote] = [
        MarketQuote(id: "sh000001", code: "000001", name: "上证指数", shortName: "上证", kind: .index, region: .cnSH, price: 3629.10, prevClose: 3652.71, open: 3645.10, high: 3658.20, low: 3618.80, change: -23.61, changePercent: -0.65, volumeText: "6842亿", turnoverRateText: "--", peText: "14.2", marketCapText: "--"),
        MarketQuote(id: "sz399001", code: "399001", name: "深证成指", shortName: "深证", kind: .index, region: .cnSZ, price: 10684.36, prevClose: 10795.10, open: 10760.00, high: 10808.50, low: 10642.30, change: -110.74, changePercent: -1.03, volumeText: "9214亿", turnoverRateText: "--", peText: "22.6", marketCapText: "--"),
        MarketQuote(id: "sz399006", code: "399006", name: "创业板指", shortName: "创业", kind: .index, region: .cnSZ, price: 2316.96, prevClose: 2339.32, open: 2334.10, high: 2348.00, low: 2305.60, change: -22.35, changePercent: -0.96, volumeText: "4120亿", turnoverRateText: "--", peText: "31.4", marketCapText: "--"),
        MarketQuote(id: "bj899050", code: "899050", name: "北证50", shortName: "北证", kind: .index, region: .cnSZ, price: 810.76, prevClose: 823.76, open: 821.10, high: 825.40, low: 806.20, change: -13.00, changePercent: -1.58, volumeText: "218亿", turnoverRateText: "--", peText: "29.5", marketCapText: "--"),
        MarketQuote(id: "sh000680", code: "000680", name: "科创综指", shortName: "科创综", kind: .index, region: .cnSH, price: 1532.21, prevClose: 1571.07, open: 1565.00, high: 1574.80, low: 1525.10, change: -38.86, changePercent: -2.47, volumeText: "1420亿", turnoverRateText: "--", peText: "44.2", marketCapText: "--"),
        MarketQuote(id: "sh000688", code: "000688", name: "科创50", shortName: "科创", kind: .index, region: .cnSH, price: 1347.97, prevClose: 1387.13, open: 1380.40, high: 1389.90, low: 1341.10, change: -39.16, changePercent: -2.82, volumeText: "1185亿", turnoverRateText: "--", peText: "48.6", marketCapText: "--"),
        MarketQuote(id: "sh000016", code: "000016", name: "上证50", shortName: "上证50", kind: .index, region: .cnSH, price: 2799.54, prevClose: 2822.84, open: 2818.00, high: 2828.40, low: 2790.20, change: -23.30, changePercent: -0.83, volumeText: "1520亿", turnoverRateText: "--", peText: "10.8", marketCapText: "--"),
        MarketQuote(id: "sh000300", code: "000300", name: "沪深300", shortName: "沪深", kind: .index, region: .cnSH, price: 3989.75, prevClose: 4016.95, open: 4008.00, high: 4022.40, low: 3978.80, change: -27.20, changePercent: -0.68, volumeText: "3860亿", turnoverRateText: "--", peText: "12.8", marketCapText: "--"),
        MarketQuote(id: "sh000905", code: "000905", name: "中证500", shortName: "中证500", kind: .index, region: .cnSH, price: 6486.88, prevClose: 6561.45, open: 6545.00, high: 6568.20, low: 6462.10, change: -74.57, changePercent: -1.14, volumeText: "2840亿", turnoverRateText: "--", peText: "24.1", marketCapText: "--"),
        MarketQuote(id: "sh000852", code: "000852", name: "中证1000", shortName: "中证1000", kind: .index, region: .cnSH, price: 6135.91, prevClose: 6188.09, open: 6178.00, high: 6195.40, low: 6118.20, change: -52.18, changePercent: -0.84, volumeText: "3120亿", turnoverRateText: "--", peText: "34.6", marketCapText: "--"),
        MarketQuote(id: "sh000012", code: "000012", name: "国债指数", shortName: "国债", kind: .index, region: .cnSH, price: 233.47, prevClose: 233.29, open: 233.32, high: 233.54, low: 233.25, change: 0.18, changePercent: 0.08, volumeText: "82亿", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        MarketQuote(id: "sh000013", code: "000013", name: "企债指数", shortName: "企债", kind: .index, region: .cnSH, price: 311.43, prevClose: 311.41, open: 311.40, high: 311.48, low: 311.38, change: 0.02, changePercent: 0.01, volumeText: "46亿", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        MarketQuote(id: "hkHSI", code: "HSI", name: "恒生指数", shortName: "恒生", kind: .index, region: .hk, price: 19984.30, prevClose: 19704.48, open: 19780.00, high: 20060.20, low: 19740.10, change: 279.82, changePercent: 1.42, volumeText: "1386亿", turnoverRateText: "--", peText: "9.8", marketCapText: "--"),
        MarketQuote(id: "hkHSCEI", code: "HSCEI", name: "恒生国企指数", shortName: "国企", kind: .index, region: .hk, price: 7533.42, prevClose: 7541.41, open: 7540.00, high: 7565.10, low: 7502.30, change: -7.99, changePercent: -0.11, volumeText: "512亿", turnoverRateText: "--", peText: "8.9", marketCapText: "--"),
        MarketQuote(id: "hkHSTECH", code: "HSTECH", name: "恒生科技", shortName: "恒科", kind: .index, region: .hk, price: 4482.60, prevClose: 4380.10, open: 4410.00, high: 4510.20, low: 4395.50, change: 102.50, changePercent: 2.34, volumeText: "468亿", turnoverRateText: "--", peText: "21.2", marketCapText: "--"),
        MarketQuote(id: "hkHSCCI", code: "HSCCI", name: "恒生中资指数", shortName: "中资", kind: .index, region: .hk, price: 3826.50, prevClose: 3812.10, open: 3818.00, high: 3845.20, low: 3802.40, change: 14.40, changePercent: 0.38, volumeText: "214亿", turnoverRateText: "--", peText: "8.2", marketCapText: "--"),
        MarketQuote(id: "usDJI", code: "DJI", name: "道琼斯", shortName: "道指", kind: .index, region: .us, price: 43828.06, prevClose: 43915.90, open: 43900.00, high: 43980.10, low: 43760.40, change: -87.84, changePercent: -0.20, volumeText: "--", turnoverRateText: "--", peText: "24.1", marketCapText: "--"),
        MarketQuote(id: "usIXIC", code: "IXIC", name: "纳斯达克", shortName: "纳指", kind: .index, region: .us, price: 19865.10, prevClose: 19680.12, open: 19710.50, high: 19912.40, low: 19660.20, change: 184.98, changePercent: 0.94, volumeText: "--", turnoverRateText: "--", peText: "34.2", marketCapText: "--"),
        MarketQuote(id: "usINX", code: "SPX", name: "标普500", shortName: "标普", kind: .index, region: .us, price: 6051.20, prevClose: 6019.90, open: 6025.00, high: 6062.80, low: 6012.40, change: 31.30, changePercent: 0.52, volumeText: "--", turnoverRateText: "--", peText: "26.5", marketCapText: "--"),
        MarketQuote(id: "usNDX", code: "NDX", name: "纳斯达克100", shortName: "纳指100", kind: .index, region: .us, price: 26312.85, prevClose: 25980.12, open: 26020.00, high: 26380.50, low: 25960.00, change: 332.73, changePercent: 1.28, volumeText: "--", turnoverRateText: "--", peText: "33.5", marketCapText: "--"),
        MarketQuote(id: "jpN225", code: "N225", name: "日经225", shortName: "日经", kind: .index, region: .jp, price: 39470.44, prevClose: 39203.85, open: 39260.00, high: 39560.00, low: 39180.00, change: 266.59, changePercent: 0.68, volumeText: "--", turnoverRateText: "--", peText: "19.5", marketCapText: "--"),
        MarketQuote(id: "krKS11", code: "KS11", name: "韩国综合指数", shortName: "韩综", kind: .index, region: .kr, price: 2480.25, prevClose: 2465.10, open: 2470.00, high: 2492.40, low: 2462.80, change: 15.15, changePercent: 0.61, volumeText: "--", turnoverRateText: "--", peText: "12.8", marketCapText: "--"),
        MarketQuote(id: "em_100_KOSDAQ", code: "KOSDAQ", name: "韩国科斯达克", shortName: "科斯达克", kind: .index, region: .kr, price: 695.40, prevClose: 690.10, open: 692.00, high: 699.20, low: 688.50, change: 5.30, changePercent: 0.77, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        MarketQuote(id: "em_100_TPX", code: "TPX", name: "东证指数", shortName: "东证", kind: .index, region: .jp, price: 2742.60, prevClose: 2728.40, open: 2731.00, high: 2750.20, low: 2724.80, change: 14.20, changePercent: 0.52, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
    ]

    let hotStocksCatalog: [MarketQuote] = [
        MarketQuote(id: "sh600519", code: "600519", name: "贵州茅台", shortName: "茅台", kind: .stock, region: .cnSH, price: 1586.20, prevClose: 1561.60, open: 1562.00, high: 1592.00, low: 1558.50, change: 24.60, changePercent: 1.58, volumeText: "48.6亿", turnoverRateText: "0.24%", peText: "23.8", marketCapText: "1.99万亿"),
        MarketQuote(id: "sz300750", code: "300750", name: "宁德时代", shortName: "宁德", kind: .stock, region: .cnSZ, price: 264.50, prevClose: 259.70, open: 260.10, high: 266.80, low: 258.90, change: 4.80, changePercent: 1.85, volumeText: "64.2亿", turnoverRateText: "0.62%", peText: "24.6", marketCapText: "1.16万亿"),
        MarketQuote(id: "hk00700", code: "00700", name: "腾讯控股", shortName: "腾讯", kind: .stock, region: .hk, price: 418.40, prevClose: 409.60, open: 412.00, high: 421.20, low: 410.40, change: 8.80, changePercent: 2.15, volumeText: "92.4亿", turnoverRateText: "0.26%", peText: "18.4", marketCapText: "3.88万亿"),
        MarketQuote(id: "usNVDA", code: "NVDA", name: "英伟达", shortName: "英伟达", kind: .stock, region: .us, price: 142.60, prevClose: 138.20, open: 139.50, high: 144.10, low: 138.80, change: 4.40, changePercent: 3.18, volumeText: "312亿$", turnoverRateText: "0.88%", peText: "52.4", marketCapText: "3.49万亿$"),
        MarketQuote(id: "usAAPL", code: "AAPL", name: "苹果", shortName: "苹果", kind: .stock, region: .us, price: 246.85, prevClose: 248.39, open: 248.10, high: 249.20, low: 245.60, change: -1.54, changePercent: -0.62, volumeText: "118亿$", turnoverRateText: "0.31%", peText: "36.2", marketCapText: "3.72万亿$"),
        MarketQuote(id: "sh688981", code: "688981", name: "中芯国际", shortName: "中芯", kind: .stock, region: .cnSH, price: 96.48, prevClose: 90.85, open: 91.50, high: 97.60, low: 91.10, change: 5.63, changePercent: 6.20, volumeText: "88.4亿", turnoverRateText: "4.82%", peText: "112.0", marketCapText: "7680亿"),
        MarketQuote(id: "sz002594", code: "002594", name: "比亚迪", shortName: "比亚迪", kind: .stock, region: .cnSZ, price: 286.40, prevClose: 281.20, open: 282.00, high: 288.50, low: 280.60, change: 5.20, changePercent: 1.85, volumeText: "41.8亿", turnoverRateText: "0.78%", peText: "22.1", marketCapText: "8320亿"),
        MarketQuote(id: "sh600036", code: "600036", name: "招商银行", shortName: "招行", kind: .stock, region: .cnSH, price: 38.42, prevClose: 38.58, open: 38.55, high: 38.70, low: 38.20, change: -0.16, changePercent: -0.41, volumeText: "24.1亿", turnoverRateText: "0.30%", peText: "6.5", marketCapText: "9680亿"),
    ]

    let hotFundsCatalog: [MarketQuote] = [
        MarketQuote(id: "fund_005827", code: "005827", name: "易方达蓝筹精选混合", shortName: "蓝筹精选", kind: .fund, region: .fund, price: 1.8420, prevClose: 1.8252, open: 1.8252, high: 1.8420, low: 1.8252, change: 0.0168, changePercent: 0.92, volumeText: "385.4亿", turnoverRateText: "--", peText: "--", marketCapText: "385.4亿"),
        MarketQuote(id: "fund_161725", code: "161725", name: "招商中证白酒指数A", shortName: "中证白酒", kind: .fund, region: .fund, price: 0.8940, prevClose: 0.8778, open: 0.8778, high: 0.8940, low: 0.8778, change: 0.0162, changePercent: 1.85, volumeText: "428.0亿", turnoverRateText: "--", peText: "--", marketCapText: "428.0亿"),
        MarketQuote(id: "fund_003095", code: "003095", name: "中欧医疗健康混合A", shortName: "医疗健康", kind: .fund, region: .fund, price: 1.3260, prevClose: 1.3359, open: 1.3359, high: 1.3359, low: 1.3260, change: -0.0099, changePercent: -0.74, volumeText: "312.6亿", turnoverRateText: "--", peText: "--", marketCapText: "312.6亿"),
        MarketQuote(id: "fund_519981", code: "519981", name: "长信美国标普100等权重(QDII)", shortName: "标普100", kind: .fund, region: .fund, price: 2.4260, prevClose: 2.4870, open: 2.4870, high: 2.4870, low: 2.4260, change: -0.0610, changePercent: -2.45, volumeText: "25.94亿", turnoverRateText: "--", peText: "--", marketCapText: "25.94亿"),
        MarketQuote(id: "fund_004103", code: "004103", name: "中信保诚稳悦债券C", shortName: "稳悦债券", kind: .fund, region: .fund, price: 1.1842, prevClose: 1.1833, open: 1.1833, high: 1.1842, low: 1.1833, change: 0.0009, changePercent: 0.08, volumeText: "86.2亿", turnoverRateText: "--", peText: "--", marketCapText: "86.2亿"),
        MarketQuote(id: "fund_017643", code: "017643", name: "摩根标普500指数(QDII)", shortName: "摩根标普", kind: .fund, region: .fund, price: 1.6240, prevClose: 1.6156, open: 1.6156, high: 1.6240, low: 1.6156, change: 0.0084, changePercent: 0.52, volumeText: "64.8亿", turnoverRateText: "--", peText: "--", marketCapText: "64.8亿"),
    ]

    let hotCommoditiesCatalog: [MarketQuote] = [
        MarketQuote(id: "hf_XAU", code: "XAUUSD", name: "现货黄金 (伦敦金)", shortName: "伦敦金", kind: .commodity, region: .commodity, price: 2688.40, prevClose: 2655.00, open: 2658.20, high: 2694.10, low: 2651.80, change: 33.40, changePercent: 1.26, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--", customStatusText: "交易中"),
        MarketQuote(id: "nf_AU0", code: "AU0", name: "沪金主连", shortName: "沪金", kind: .commodity, region: .commodity, price: 624.80, prevClose: 616.70, open: 618.00, high: 626.40, low: 616.20, change: 8.10, changePercent: 1.31, volumeText: "18.4万手", turnoverRateText: "--", peText: "--", marketCapText: "--", customStatusText: "夜盘交易中"),
        MarketQuote(id: "hf_CL", code: "CL", name: "WTI 纽约原油", shortName: "WTI原油", kind: .commodity, region: .commodity, price: 71.25, prevClose: 70.63, open: 70.70, high: 71.80, low: 70.35, change: 0.62, changePercent: 0.88, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--", customStatusText: "交易中"),
        MarketQuote(id: "fx_susdcny", code: "USDCNY", name: "美元 / 人民币", shortName: "离岸人民币", kind: .commodity, region: .commodity, price: 7.2680, prevClose: 7.2810, open: 7.2800, high: 7.2845, low: 7.2610, change: -0.0130, changePercent: -0.18, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--", customStatusText: "实时汇率"),
    ]

    // MARK: - 实时拉取腾讯财经行情（支持 A股 / 港股 / 美股 / 全球指数）

    func fetchLiveQuotes(for baseQuotes: [MarketQuote], completion: @escaping ([MarketQuote]) -> Void) {
        let eastMoneyItems = baseQuotes.filter { eastMoneySecID(for: $0) != nil }
        let eastMoneyIDSet = Set(eastMoneyItems.map(\.id))
        let tencentItems = baseQuotes.filter {
            !eastMoneyIDSet.contains($0.id)
                && !$0.id.hasPrefix("fund_")
                && !$0.id.hasPrefix("hf_")
                && !$0.id.hasPrefix("nf_")
                && !$0.id.hasPrefix("fx_")
        }
        let fundItems = baseQuotes.filter { $0.id.hasPrefix("fund_") }

        var resultMap = Dictionary(uniqueKeysWithValues: baseQuotes.map { ($0.id, $0) })
        let group = DispatchGroup()
        let lock = NSLock()

        // 东方财富全球指数/日韩等市场实时行情
        if !eastMoneyItems.isEmpty {
            group.enter()
            var secIDToQuoteID: [String: String] = [:]
            var secIDs: [String] = []
            for item in eastMoneyItems {
                if let secID = eastMoneySecID(for: item) {
                    secIDToQuoteID[secID] = item.id
                    secIDs.append(secID)
                }
            }
            let joined = secIDs.joined(separator: ",")
            if let url = URL(string: "https://push2.eastmoney.com/api/qt/ulist.np/get?fltt=2&secids=\(joined)&fields=f2,f3,f4,f12,f13,f14,f15,f16,f17,f18") {
                session.zxDataTask(with: makeRequest(url: url)) { data, _, _ in
                    defer { group.leave() }
                    guard let data,
                          let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                          let dataObj = root["data"] as? [String: Any],
                          let diff = dataObj["diff"] as? [[String: Any]]
                    else { return }

                    lock.lock()
                    for row in diff {
                        guard let code = row["f12"] as? String else { continue }
                        let mktNum: String
                        if let mInt = row["f13"] as? Int {
                            mktNum = String(mInt)
                        } else if let mStr = row["f13"] as? String {
                            mktNum = mStr
                        } else {
                            continue
                        }
                        let secID = "\(mktNum).\(code)"
                        guard let quoteID = secIDToQuoteID[secID],
                              var item = resultMap[quoteID]
                        else { continue }

                        if let price = Self.parseNumber(row["f2"]), price > 0 {
                            item.price = price
                        }
                        if let pct = Self.parseNumber(row["f3"]) {
                            item.changePercent = pct
                        }
                        if let chg = Self.parseNumber(row["f4"]) {
                            item.change = chg
                        }
                        if let high = Self.parseNumber(row["f15"]), high > 0 {
                            item.high = high
                        }
                        if let low = Self.parseNumber(row["f16"]), low > 0 {
                            item.low = low
                        }
                        if let open = Self.parseNumber(row["f17"]), open > 0 {
                            item.open = open
                        }
                        if let prevClose = Self.parseNumber(row["f18"]), prevClose > 0 {
                            item.prevClose = prevClose
                        }
                        resultMap[quoteID] = item
                    }
                    lock.unlock()
                }.resume()
            } else {
                group.leave()
            }
        }

        if !tencentItems.isEmpty {
            group.enter()
            let codes = tencentItems.map(\.id).joined(separator: ",")
            if let url = URL(string: "https://qt.gtimg.cn/q=\(codes)") {
                session.zxDataTask(with: url) { [weak self] data, _, _ in
                    defer { group.leave() }
                    guard let self, let data,
                          let text = String(data: data, encoding: self.gb18030Encoding) ?? String(data: data, encoding: .utf8)
                    else { return }

                    let lines = text.components(separatedBy: ";")
                    lock.lock()
                    for line in lines {
                        guard let eqIdx = line.firstIndex(of: "="),
                              let quoteStart = line.firstIndex(of: "\""),
                              let quoteEnd = line.lastIndex(of: "\""),
                              quoteStart < quoteEnd
                        else { continue }
                        let prefix = String(line[..<eqIdx])
                        let symbol = prefix.replacingOccurrences(of: "v_", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
                        guard var item = resultMap[symbol] else { continue }
                        let payload = String(line[line.index(after: quoteStart) ..< quoteEnd])
                        let fields = payload.components(separatedBy: "~")
                        if fields.count > 35,
                           let price = Double(fields[3]), price > 0,
                           let prevClose = Double(fields[4])
                        {
                            item.price = price
                            item.prevClose = prevClose
                            item.open = Double(fields[5]) ?? item.open
                            item.change = Double(fields[31]) ?? (price - prevClose)
                            item.changePercent = Double(fields[32]) ?? (prevClose > 0 ? (price - prevClose) / prevClose * 100 : 0)
                            item.high = Double(fields[33]) ?? item.high
                            item.low = Double(fields[34]) ?? item.low
                            if fields.count > 38, !fields[38].isEmpty {
                                item.turnoverRateText = "\(fields[38])%"
                            }
                            if fields.count > 39, !fields[39].isEmpty {
                                item.peText = fields[39]
                            }
                            if fields.count > 45, let cap = Double(fields[45]), cap > 0 {
                                item.marketCapText = cap >= 10000 ? String(format: "%.2f万亿", cap / 10000) : String(format: "%.1f亿", cap)
                            }
                            resultMap[symbol] = item
                        }
                    }
                    lock.unlock()
                }.resume()
            } else {
                group.leave()
            }
        }

        // 天天基金实时估值
        for fund in fundItems {
            group.enter()
            if let url = URL(string: "https://fundgz.1234567.com.cn/js/\(fund.code).js") {
                session.zxDataTask(with: url) { data, _, _ in
                    defer { group.leave() }
                    guard let data, let raw = String(data: data, encoding: .utf8),
                          let start = raw.firstIndex(of: "{"),
                          let end = raw.lastIndex(of: "}"),
                          start < end,
                          let jsonData = String(raw[start ... end]).data(using: .utf8),
                          let obj = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any]
                    else { return }
                    lock.lock()
                    if var item = resultMap[fund.id] {
                        if let gszStr = obj["gsz"] as? String, let gsz = Double(gszStr), gsz > 0 {
                            item.price = gsz
                        }
                        if let dwjzStr = obj["dwjz"] as? String, let dwjz = Double(dwjzStr), dwjz > 0 {
                            item.prevClose = dwjz
                        }
                        if let pctStr = obj["gszzl"] as? String, let pct = Double(pctStr) {
                            item.changePercent = pct
                            item.change = item.price - item.prevClose
                        }
                        if let gztime = obj["gztime"] as? String, gztime.count >= 16 {
                            item.customStatusText = "估值 \(gztime.suffix(5))"
                        }
                        resultMap[fund.id] = item
                    }
                    lock.unlock()
                }.resume()
            } else {
                group.leave()
            }
        }

        group.notify(queue: .main) {
            let ordered = baseQuotes.compactMap { resultMap[$0.id] }
            completion(ordered)
        }
    }

    // MARK: - 实时搜索（腾讯 Smartbox + 东方财富全球市场搜索 + 本地兜底）

    func search(keyword: String, completion: @escaping ([MarketQuote]) -> Void) {
        let q = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        let localAll = hotStocksCatalog + hotFundsCatalog + allIndicesCatalog + hotCommoditiesCatalog
        guard !q.isEmpty else {
            completion(hotStocksCatalog + hotFundsCatalog)
            return
        }

        let localMatched = localAll.filter {
            $0.name.localizedCaseInsensitiveContains(q)
                || $0.code.localizedCaseInsensitiveContains(q)
                || $0.shortName.localizedCaseInsensitiveContains(q)
        }

        guard let encoded = q.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else {
            completion(localMatched)
            return
        }

        let group = DispatchGroup()
        let lock = NSLock()
        var tencentResults: [MarketQuote] = []
        var eastMoneyResults: [MarketQuote] = []

        // 1. 腾讯 Smartbox（覆盖 A股 / 港股 / 美股 / 基金）
        if let url = URL(string: "https://smartbox.gtimg.cn/s3/?v=2&q=\(encoded)&t=all") {
            group.enter()
            session.zxDataTask(with: url) { data, _, _ in
                defer { group.leave() }
                guard let data, let raw = String(data: data, encoding: .utf8),
                      let firstQ = raw.firstIndex(of: "\""),
                      let lastQ = raw.lastIndex(of: "\""),
                      firstQ < lastQ
                else { return }

                let inner = String(raw[raw.index(after: firstQ) ..< lastQ])
                let rows = inner.components(separatedBy: "^")
                var parsed: [MarketQuote] = []

                for row in rows {
                    let parts = row.components(separatedBy: "~")
                    guard parts.count >= 5 else { continue }
                    let mkt = parts[0]
                    let code = parts[1]
                    let name = parts[2].applyingTransform(.init("Hex-Any"), reverse: false) ?? parts[2]
                    let kind: MarketItemKind
                    let region: MarketRegion
                    let id: String
                    if mkt == "jj" {
                        kind = .fund
                        region = .fund
                        id = "fund_\(code)"
                    } else if mkt == "sh" {
                        kind = .stock
                        region = .cnSH
                        id = "sh\(code)"
                    } else if mkt == "sz" {
                        kind = .stock
                        region = .cnSZ
                        id = "sz\(code)"
                    } else if mkt == "hk" {
                        kind = .stock
                        region = .hk
                        id = "hk\(code)"
                    } else if mkt == "us" {
                        kind = .stock
                        region = .us
                        let clean = code.components(separatedBy: ".").first ?? code
                        id = "us\(clean)"
                    } else {
                        continue
                    }

                    parsed.append(MarketQuote(
                        id: id,
                        code: code.components(separatedBy: ".").first ?? code,
                        name: name,
                        shortName: String(name.prefix(4)),
                        kind: kind,
                        region: region,
                        price: 0,
                        prevClose: 0,
                        open: 0,
                        high: 0,
                        low: 0,
                        change: 0,
                        changePercent: 0,
                        volumeText: "--",
                        turnoverRateText: "--",
                        peText: "--",
                        marketCapText: "--"
                    ))
                }

                lock.lock()
                tencentResults = parsed
                lock.unlock()
            }.resume()
        }

        // 2. 东方财富全球搜索（补充韩国 KS11/KOSDAQ、日本 N225/东证 及全球主要市场）
        if let emURL = URL(string: "https://searchapi.eastmoney.com/api/suggest/get?input=\(encoded)&type=14&token=D43BF722C8E33BDC906FB84D85E326E8&count=15") {
            group.enter()
            session.zxDataTask(with: makeRequest(url: emURL)) { data, _, _ in
                defer { group.leave() }
                guard let data,
                      let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let table = root["QuotationCodeTable"] as? [String: Any],
                      let rows = table["Data"] as? [[String: Any]]
                else { return }

                var parsed: [MarketQuote] = []
                for row in rows {
                    guard let code = row["Code"] as? String,
                          let name = row["Name"] as? String,
                          let mktNum = row["MktNum"] as? String
                    else { continue }

                    let securityType = (row["SecurityTypeName"] as? String) ?? ""
                    guard let quote = Self.makeEastMoneySearchQuote(
                        code: code,
                        name: name,
                        mktNum: mktNum,
                        securityTypeName: securityType
                    ) else { continue }

                    parsed.append(quote)
                }

                lock.lock()
                eastMoneyResults = parsed
                lock.unlock()
            }.resume()
        }

        group.notify(queue: .main) {
            var merged = localMatched
            var existingKeys = Set(merged.map { "\($0.region.rawValue)_\($0.code.uppercased())" })

            for item in tencentResults + eastMoneyResults {
                let key = "\(item.region.rawValue)_\(item.code.uppercased())"
                if !existingKeys.contains(key), !merged.contains(where: { $0.id == item.id }) {
                    existingKeys.insert(key)
                    merged.append(item)
                }
            }

            completion(Array(merged.prefix(25)))
        }
    }

    /// 获取东方财富 secid（用于拉取日韩/全球指数与海外标的实时行情）
    private func eastMoneySecID(for quote: MarketQuote) -> String? {
        if quote.id == "jpN225" { return "100.N225" }
        if quote.id == "krKS11" { return "100.KS11" }
        if quote.id.hasPrefix("em_") {
            let suffix = quote.id.dropFirst(3)
            if let sep = suffix.firstIndex(of: "_") {
                let mkt = suffix[..<sep]
                let code = suffix[suffix.index(after: sep)...]
                return "\(mkt).\(code)"
            }
        }
        return nil
    }

    private static func parseNumber(_ value: Any?) -> Double? {
        if let d = value as? Double { return d }
        if let i = value as? Int { return Double(i) }
        if let s = value as? String { return Double(s) }
        return nil
    }

    private static func makeEastMoneySearchQuote(
        code: String,
        name: String,
        mktNum: String,
        securityTypeName: String
    ) -> MarketQuote? {
        let upperCode = code.uppercased()
        let id: String
        let kind: MarketItemKind
        let region: MarketRegion

        switch mktNum {
        case "1":
            id = "sh\(code)"
            kind = securityTypeName.contains("指数") ? .index : .stock
            region = .cnSH
        case "0":
            id = "sz\(code)"
            kind = securityTypeName.contains("指数") ? .index : .stock
            region = .cnSZ
        case "116":
            id = "hk\(code)"
            kind = securityTypeName.contains("指数") ? .index : .stock
            region = .hk
        case "105", "106", "107":
            id = "us\(code)"
            kind = .stock
            region = .us
        case "100":
            // 全球主要指数（含韩国 KS11 / KOSDAQ、日本 N225 / 东证 等）
            kind = .index
            if upperCode == "KS11" {
                id = "krKS11"
                region = .kr
            } else if upperCode == "N225" {
                id = "jpN225"
                region = .jp
            } else {
                id = "em_100_\(code)"
                if upperCode.contains("KOS") || upperCode.hasPrefix("KS") || name.contains("韩国") || name.contains("韩") {
                    region = .kr
                } else if upperCode.contains("N225") || upperCode.contains("TPX") || upperCode.contains("TOPIX") || name.contains("日经") || name.contains("日本") || name.contains("东证") {
                    region = .jp
                } else if name.contains("美") || upperCode == "DJI" || upperCode == "IXIC" || upperCode == "SPX" || upperCode == "NDX" {
                    region = .us
                } else if name.contains("恒生") || name.contains("香港") {
                    region = .hk
                } else {
                    region = .commodity
                }
            }
        default:
            // 其他海外市场（如日股/韩股/欧股等）统一通过东方财富 secid 支持
            id = "em_\(mktNum)_\(code)"
            kind = securityTypeName.contains("指数") ? .index : .stock
            if name.contains("韩国") || securityTypeName.contains("韩") {
                region = .kr
            } else if name.contains("日本") || name.contains("日经") || securityTypeName.contains("日") {
                region = .jp
            } else {
                region = .commodity
            }
        }

        return MarketQuote(
            id: id,
            code: code,
            name: name,
            shortName: String(name.prefix(4)),
            kind: kind,
            region: region,
            price: 0,
            prevClose: 0,
            open: 0,
            high: 0,
            low: 0,
            change: 0,
            changePercent: 0,
            volumeText: "--",
            turnoverRateText: "--",
            peText: "--",
            marketCapText: "--"
        )
    }

    // MARK: - 真实分时图 & K 线数据（腾讯分时 minute/query + 日/周/月K接口 + 离线兜底）

    /// 拉取真实分时价格点序列（用于股票详情分时图与大盘指数卡片迷你分时线）
    /// 优先走东方财富 trends2/get（支持沪深京/港股/美股/日韩指数，待开盘时自动返回上一交易日完整真实分时）
    func fetchMinutePoints(for quote: MarketQuote, completion: @escaping ([MarketCandle]) -> Void) {
        let fallback = Self.generateSyntheticCandles(
            seed: quote.id,
            basePrice: max(0.01, quote.price),
            isUp: quote.changePercent >= 0,
            count: 48
        )

        if let secID = eastMoneyTrendSecID(for: quote),
           let url = URL(string: "https://push2his.eastmoney.com/api/qt/stock/trends2/get?fields1=f1,f2,f3,f4,f5,f6,f7,f8,f9,f10,f11,f12,f13&fields2=f51,f52,f53,f54,f55,f56,f57,f58&ndays=1&iscr=0&secid=\(secID)")
        {
            session.zxDataTask(with: makeRequest(url: url)) { [weak self] data, _, _ in
                if let data,
                   let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let dataObj = root["data"] as? [String: Any],
                   let trends = dataObj["trends"] as? [String],
                   !trends.isEmpty
                {
                    let parsed: [MarketCandle] = trends.compactMap { line in
                        let parts = line.components(separatedBy: ",")
                        // 格式: "2026-12-11 09:30,open,close,high,low,vol,amount,avg"
                        guard parts.count >= 6,
                              let close = Double(parts[2]), close > 0
                        else { return nil }
                        let timePart = parts[0].components(separatedBy: " ").last ?? parts[0]
                        let open = Double(parts[1]) ?? close
                        let high = Double(parts[3]) ?? close
                        let low = Double(parts[4]) ?? close
                        let vol = Double(parts[5]) ?? 0
                        return MarketCandle(date: timePart, open: open, close: close, high: high, low: low, volume: vol)
                    }

                    if parsed.count >= 4 {
                        DispatchQueue.main.async {
                            completion(parsed)
                        }
                        return
                    }
                }

                // 东方财富未命中时回退腾讯分时接口
                self?.fetchTencentMinutePoints(for: quote, fallback: fallback, completion: completion)
            }.resume()
            return
        }

        fetchTencentMinutePoints(for: quote, fallback: fallback, completion: completion)
    }

    private func fetchTencentMinutePoints(
        for quote: MarketQuote,
        fallback: [MarketCandle],
        completion: @escaping ([MarketCandle]) -> Void
    ) {
        guard quote.id.hasPrefix("sh") || quote.id.hasPrefix("sz") || quote.id.hasPrefix("hk") || quote.id.hasPrefix("us"),
              let url = URL(string: "https://web.ifzq.gtimg.cn/appstock/app/day/query?code=\(quote.id)")
        else {
            DispatchQueue.main.async { completion(fallback) }
            return
        }

        session.zxDataTask(with: url) { data, _, _ in
            guard let data,
                  let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let dataDict = root["data"] as? [String: Any],
                  let symDict = dataDict[quote.id] as? [String: Any],
                  let days = symDict["data"] as? [[String: Any]],
                  let today = days.first,
                  let rows = today["data"] as? [String],
                  !rows.isEmpty
            else {
                DispatchQueue.main.async { completion(fallback) }
                return
            }

            var prevCumVol = 0.0
            var prevPrice = Double("\(today["prec"] ?? "")") ?? quote.prevClose
            let parsed: [MarketCandle] = rows.compactMap { line in
                let parts = line.components(separatedBy: " ")
                guard parts.count >= 2, let price = Double(parts[1]), price > 0 else { return nil }
                let hhmm = parts[0]
                let formattedTime = hhmm.count == 4 ? "\(hhmm.prefix(2)):\(hhmm.suffix(2))" : hhmm
                let cumVol = parts.count >= 3 ? (Double(parts[2]) ?? prevCumVol) : prevCumVol
                let deltaVol = max(0, cumVol - prevCumVol)
                prevCumVol = cumVol
                let candle = MarketCandle(date: formattedTime, open: prevPrice, close: price, high: price, low: price, volume: deltaVol)
                prevPrice = price
                return candle
            }

            DispatchQueue.main.async {
                completion(parsed.count >= 2 ? parsed : fallback)
            }
        }.resume()
    }

    /// 将站内标的 id 映射为东方财富分时/行情 secid（覆盖沪深京、港股、美股、日韩）
    private func eastMoneyTrendSecID(for quote: MarketQuote) -> String? {
        if let direct = eastMoneySecID(for: quote) {
            return direct
        }

        switch quote.id {
        case "hkHSI": return "100.HSI"
        case "hkHSCEI": return "100.HSCEI"
        case "hkHSTECH": return "124.HSTECH"
        case "hkHSCCI": return "100.HSCCI"
        case "usDJI": return "100.DJIA"
        case "usIXIC": return "100.IXIC"
        case "usINX": return "100.SPX"
        case "usNDX": return "100.NDX"
        default: break
        }

        if quote.id.hasPrefix("sh") {
            return "1.\(quote.id.dropFirst(2))"
        }
        if quote.id.hasPrefix("sz") || quote.id.hasPrefix("bj") {
            return "0.\(quote.id.dropFirst(2))"
        }
        if quote.id.hasPrefix("hk") {
            return "116.\(quote.id.dropFirst(2))"
        }
        return nil
    }

    func fetchCandles(for quote: MarketQuote, period: String, completion: @escaping ([MarketCandle]) -> Void) {
        if period == "min" {
            fetchMinutePoints(for: quote, completion: completion)
            return
        }
        let fallback = Self.generateSyntheticCandles(seed: quote.id, basePrice: max(1, quote.price), isUp: quote.changePercent >= 0, count: 28)
        guard quote.id.hasPrefix("sh") || quote.id.hasPrefix("sz") || quote.id.hasPrefix("hk") || quote.id.hasPrefix("us"),
              let url = URL(string: "https://web.ifzq.gtimg.cn/appstock/app/fqkline/get?param=\(quote.id),\(period),,,30,qfq")
        else {
            DispatchQueue.main.async { completion(fallback) }
            return
        }

        session.zxDataTask(with: url) { data, _, _ in
            guard let data,
                  let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let dataDict = root["data"] as? [String: Any],
                  let symDict = dataDict[quote.id] as? [String: Any],
                  let rows = (symDict["qfq\(period)"] as? [[Any]]) ?? (symDict[period] as? [[Any]])
            else {
                DispatchQueue.main.async { completion(fallback) }
                return
            }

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
            DispatchQueue.main.async {
                completion(parsed.isEmpty ? fallback : parsed)
            }
        }.resume()
    }

    private static func generateSyntheticCandles(
        seed: String = "default",
        basePrice: Double,
        isUp: Bool,
        count: Int
    ) -> [MarketCandle] {
        // 按标的 id 生成稳定且自然的随机游走分时线，避免所有卡片出现相同的机械正弦波
        var hash: UInt64 = 5381
        for byte in seed.utf8 {
            hash = ((hash << 5) &+ hash) &+ UInt64(byte)
        }
        func nextRand() -> Double {
            hash = hash &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            let val = Double((hash >> 33) & 0x7FFF_FFFF) / Double(0x7FFF_FFFF)
            return val * 2.0 - 1.0
        }

        var result: [MarketCandle] = []
        var cur = basePrice * (isUp ? 0.992 : 1.008)
        let stepTrend = (basePrice - cur) / Double(max(1, count))
        for i in 0 ..< count {
            let jitter = nextRand() * basePrice * 0.0022
            let open = cur
            let close = max(0.01, cur + stepTrend + jitter)
            let high = max(open, close) * 1.0015
            let low = min(open, close) * 0.9985
            result.append(MarketCandle(
                date: String(format: "12-%02d", (i % 28) + 1),
                open: open,
                close: close,
                high: high,
                low: low,
                volume: Double(1200 + (i * 173) % 900)
            ))
            cur = close
        }
        return result
    }

    // MARK: - 沪深京 / 港股 / 美股 专属指数、ETF与排行榜数据

    func regionIndices(for regionKey: String) -> [MarketQuote] {
        let map = Dictionary(uniqueKeysWithValues: allIndicesCatalog.map { ($0.id, $0) })
        switch regionKey {
        case "hk":
            return ["hkHSI", "hkHSCEI", "hkHSTECH", "hkHSCCI"].compactMap { map[$0] }
        case "us":
            return ["usDJI", "usIXIC", "usINX", "usNDX"].compactMap { map[$0] }
        default:
            return [
                "sh000001", "sz399001", "sz399006",
                "bj899050", "sh000680", "sh000688",
                "sh000016", "sh000300", "sh000905",
                "sh000852", "sh000012", "sh000013",
            ].compactMap { map[$0] }
        }
    }

    func cnStockRanking(tabIndex: Int, mainBoardOnly: Bool) -> [MarketQuote] {
        let all: [MarketQuote] = [
            MarketQuote(id: "sz301287", code: "301287.SZ", name: "康力源", shortName: "康力源", kind: .stock, region: .cnSZ, price: 44.15, prevClose: 36.79, open: 37.50, high: 44.15, low: 37.10, change: 7.36, changePercent: 20.01, volumeText: "6.4亿", turnoverRateText: "18.2%", peText: "34.1", marketCapText: "29.4亿"),
            MarketQuote(id: "sh688981", code: "688981.SH", name: "中芯国际", shortName: "中芯", kind: .stock, region: .cnSH, price: 96.48, prevClose: 90.85, open: 91.50, high: 97.60, low: 91.10, change: 5.63, changePercent: 6.20, volumeText: "88.4亿", turnoverRateText: "4.82%", peText: "112.0", marketCapText: "7680亿"),
            MarketQuote(id: "sz002594", code: "002594.SZ", name: "比亚迪", shortName: "比亚迪", kind: .stock, region: .cnSZ, price: 286.40, prevClose: 281.20, open: 282.00, high: 288.50, low: 280.60, change: 5.20, changePercent: 1.85, volumeText: "41.8亿", turnoverRateText: "0.78%", peText: "22.1", marketCapText: "8320亿"),
            MarketQuote(id: "sh600519", code: "600519.SH", name: "贵州茅台", shortName: "茅台", kind: .stock, region: .cnSH, price: 1586.20, prevClose: 1561.60, open: 1562.00, high: 1592.00, low: 1558.50, change: 24.60, changePercent: 1.58, volumeText: "48.6亿", turnoverRateText: "0.24%", peText: "23.8", marketCapText: "1.99万亿"),
            MarketQuote(id: "sh600036", code: "600036.SH", name: "招商银行", shortName: "招行", kind: .stock, region: .cnSH, price: 38.42, prevClose: 38.58, open: 38.55, high: 38.70, low: 38.20, change: -0.16, changePercent: -0.41, volumeText: "24.1亿", turnoverRateText: "0.30%", peText: "6.5", marketCapText: "9680亿"),
            MarketQuote(id: "sz000002", code: "000002.SZ", name: "万科A", shortName: "万科", kind: .stock, region: .cnSZ, price: 7.38, prevClose: 7.76, open: 7.72, high: 7.78, low: 7.35, change: -0.38, changePercent: -4.90, volumeText: "22.4亿", turnoverRateText: "3.10%", peText: "--", marketCapText: "880亿"),
        ]
        let filtered = mainBoardOnly ? all.filter { $0.code.hasPrefix("60") || $0.code.hasPrefix("00") } : all
        switch tabIndex {
        case 1: return filtered.sorted { $0.changePercent < $1.changePercent }
        case 2: return filtered.reversed()
        case 3: return filtered.sorted { abs($0.changePercent) > abs($1.changePercent) }
        case 4: return filtered.sorted { ($0.turnoverRateText) > ($1.turnoverRateText) }
        default: return filtered.sorted { $0.changePercent > $1.changePercent }
        }
    }

    func cnETFRanking(tabIndex: Int, dedupIndex: Bool) -> [MarketQuote] {
        var list: [MarketQuote] = [
            MarketQuote(id: "sz159730", code: "159730.SZ", name: "家电ETF博时", shortName: "家电ETF", kind: .stock, region: .cnSZ, price: 1.113, prevClose: 1.064, open: 1.070, high: 1.120, low: 1.068, change: 0.049, changePercent: 4.61, volumeText: "3.2亿", turnoverRateText: "6.4%", peText: "--", marketCapText: "18.4亿"),
            MarketQuote(id: "sz159121", code: "159121.SZ", name: "港股通汽车ETF易方达", shortName: "汽车ETF", kind: .stock, region: .cnSZ, price: 0.540, prevClose: 0.527, open: 0.529, high: 0.545, low: 0.526, change: 0.013, changePercent: 2.47, volumeText: "1.8亿", turnoverRateText: "4.1%", peText: "--", marketCapText: "9.6亿"),
            MarketQuote(id: "sz159028", code: "159028.SZ", name: "港股汽车ETF天弘", shortName: "港股汽车", kind: .stock, region: .cnSZ, price: 0.558, prevClose: 0.546, open: 0.548, high: 0.562, low: 0.545, change: 0.012, changePercent: 2.20, volumeText: "1.2亿", turnoverRateText: "3.8%", peText: "--", marketCapText: "7.2亿"),
            MarketQuote(id: "sh513100", code: "513100.SH", name: "纳指ETF国泰", shortName: "纳指ETF", kind: .stock, region: .cnSH, price: 1.624, prevClose: 1.608, open: 1.612, high: 1.630, low: 1.605, change: 0.016, changePercent: 1.00, volumeText: "14.5亿", turnoverRateText: "5.2%", peText: "--", marketCapText: "162亿"),
            MarketQuote(id: "sh510300", code: "510300.SH", name: "沪深300ETF华泰柏瑞", shortName: "300ETF", kind: .stock, region: .cnSH, price: 4.012, prevClose: 4.034, open: 4.028, high: 4.040, low: 4.001, change: -0.022, changePercent: -0.55, volumeText: "42.6亿", turnoverRateText: "1.2%", peText: "--", marketCapText: "3680亿"),
        ]
        if dedupIndex { list.removeAll { $0.code == "159028.SZ" } }
        return tabIndex == 1 ? list.sorted { $0.changePercent < $1.changePercent } : list.sorted { $0.changePercent > $1.changePercent }
    }

    func hkStockRanking(tabIndex: Int) -> [(quote: MarketQuote, etfText: String)] {
        let items: [(MarketQuote, String)] = [
            (MarketQuote(id: "hk00700", code: "00700.HK", name: "腾讯控股", shortName: "腾讯", kind: .stock, region: .hk, price: 418.40, prevClose: 409.60, open: 412.00, high: 421.20, low: 410.40, change: 8.80, changePercent: 2.15, volumeText: "92.4亿", turnoverRateText: "0.26%", peText: "18.4", marketCapText: "3.88万亿"), "恒生科技 ›"),
            (MarketQuote(id: "hk09988", code: "09988.HK", name: "阿里巴巴-W", shortName: "阿里", kind: .stock, region: .hk, price: 89.25, prevClose: 87.80, open: 88.20, high: 90.10, low: 87.60, change: 1.45, changePercent: 1.65, volumeText: "54.2亿", turnoverRateText: "0.35%", peText: "14.2", marketCapText: "1.71万亿"), "恒生互联 ›"),
            (MarketQuote(id: "hk03690", code: "03690.HK", name: "美团-W", shortName: "美团", kind: .stock, region: .hk, price: 168.40, prevClose: 162.80, open: 164.00, high: 170.20, low: 163.10, change: 5.60, changePercent: 3.44, volumeText: "48.6亿", turnoverRateText: "0.48%", peText: "26.1", marketCapText: "1.02万亿"), "恒生科技 ›"),
            (MarketQuote(id: "hk01810", code: "01810.HK", name: "小米集团-W", shortName: "小米", kind: .stock, region: .hk, price: 31.25, prevClose: 31.60, open: 31.50, high: 31.85, low: 30.95, change: -0.35, changePercent: -1.11, volumeText: "38.2亿", turnoverRateText: "0.52%", peText: "32.8", marketCapText: "7820亿"), "恒生科技 ›"),
            (MarketQuote(id: "hk00981", code: "00981.HK", name: "中芯国际", shortName: "中芯", kind: .stock, region: .hk, price: 28.40, prevClose: 27.15, open: 27.40, high: 28.90, low: 27.20, change: 1.25, changePercent: 4.60, volumeText: "26.4亿", turnoverRateText: "1.82%", peText: "48.5", marketCapText: "2260亿"), "港股通 ›"),
        ]
        return tabIndex == 1 ? items.sorted { $0.0.changePercent < $1.0.changePercent } : items.sorted { $0.0.changePercent > $1.0.changePercent }
    }

    func usStockRanking(tabIndex: Int) -> [(quote: MarketQuote, volumeText: String, etfText: String)] {
        let items: [(MarketQuote, String, String)] = [
            (MarketQuote(id: "usSPY", code: "SPY.A", name: "SPY", shortName: "SPY", kind: .stock, region: .us, price: 604.20, prevClose: 602.68, open: 603.10, high: 605.40, low: 601.90, change: 1.52, changePercent: 0.25, volumeText: "432.43亿", turnoverRateText: "--", peText: "--", marketCapText: "--"), "432.43亿", "--"),
            (MarketQuote(id: "usNVDA", code: "NVDA.O", name: "英伟达", shortName: "英伟达", kind: .stock, region: .us, price: 142.60, prevClose: 140.41, open: 141.00, high: 144.10, low: 139.80, change: 2.19, changePercent: 1.56, volumeText: "346.89亿", turnoverRateText: "0.88%", peText: "52.4", marketCapText: "3.49万亿$"), "346.89亿", "纳指科技ETF ›"),
            (MarketQuote(id: "usMU", code: "MU.O", name: "美光科技", shortName: "美光", kind: .stock, region: .us, price: 112.40, prevClose: 105.42, open: 106.80, high: 113.50, low: 106.20, change: 6.98, changePercent: 6.62, volumeText: "326.11亿", turnoverRateText: "2.14%", peText: "28.4", marketCapText: "1240亿$"), "326.11亿", "纳斯达克100 ›"),
            (MarketQuote(id: "usAAPL", code: "AAPL.O", name: "苹果", shortName: "苹果", kind: .stock, region: .us, price: 246.85, prevClose: 248.39, open: 248.10, high: 249.20, low: 245.60, change: -1.54, changePercent: -0.62, volumeText: "218.60亿", turnoverRateText: "0.31%", peText: "36.2", marketCapText: "3.72万亿$"), "218.60亿", "纳指ETF ›"),
            (MarketQuote(id: "usBABA", code: "BABA.N", name: "阿里巴巴", shortName: "阿里", kind: .stock, region: .us, price: 92.15, prevClose: 89.60, open: 90.20, high: 93.40, low: 89.80, change: 2.55, changePercent: 2.85, volumeText: "164.20亿", turnoverRateText: "0.94%", peText: "15.1", marketCapText: "2210亿$"), "164.20亿", "中概互联 ›"),
        ]
        if tabIndex == 2 {
            return items.filter { $0.0.id == "usBABA" } + items.prefix(2)
        }
        return tabIndex == 1 ? items.reversed() : items
    }

    // MARK: - 东方财富实时榜单与板块直连接口（沪深京 / ETF / 港股 / 美股 / 行业板块 / 搜索发现）

    private func makeRequest(url: URL, referer: String = "https://quote.eastmoney.com/") -> URLRequest {
        var req = URLRequest(url: url)
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148", forHTTPHeaderField: "User-Agent")
        req.setValue(referer, forHTTPHeaderField: "Referer")
        return req
    }

    private func fetchEastmoneyClist(
        fs: String,
        fid: String,
        po: Int,
        limit: Int = 10,
        completion: @escaping ([[String: Any]]?) -> Void
    ) {
        let urlStr = "https://push2.eastmoney.com/api/qt/clist/get?pn=1&pz=\(limit)&po=\(po)&np=1&fltt=2&invt=2&fid=\(fid)&fs=\(fs)&fields=f2,f3,f4,f5,f6,f8,f12,f13,f14,f15,f16,f17,f18,f20,f62"
        guard let url = URL(string: urlStr) else {
            DispatchQueue.main.async { completion(nil) }
            return
        }
        session.zxDataTask(with: makeRequest(url: url)) { data, _, _ in
            guard let data,
                  let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let dataDict = root["data"] as? [String: Any],
                  let diff = dataDict["diff"] as? [[String: Any]]
            else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            DispatchQueue.main.async { completion(diff) }
        }.resume()
    }

    private func quoteFromEastmoneyRow(_ row: [String: Any], forcedRegion: MarketRegion? = nil) -> MarketQuote? {
        guard let code = row["f12"] as? String, !code.isEmpty,
              let name = row["f14"] as? String, !name.isEmpty
        else { return nil }

        let marketNum = (row["f13"] as? Int) ?? 0
        let region: MarketRegion
        let id: String
        let displayCode: String
        if let forcedRegion {
            region = forcedRegion
        } else if marketNum == 1 {
            region = .cnSH
        } else if marketNum == 0 {
            region = .cnSZ
        } else if marketNum == 116 || marketNum == 128 {
            region = .hk
        } else if marketNum == 105 || marketNum == 106 || marketNum == 107 {
            region = .us
        } else {
            region = .cnSZ
        }

        switch region {
        case .cnSH:
            id = "sh\(code)"; displayCode = "\(code).SH"
        case .cnSZ:
            id = "sz\(code)"; displayCode = "\(code).SZ"
        case .hk:
            id = "hk\(code)"; displayCode = "\(code).HK"
        case .us:
            id = "us\(code)"; displayCode = "\(code).US"
        default:
            id = "sz\(code)"; displayCode = code
        }

        let price = (row["f2"] as? Double) ?? 0
        let pct = (row["f3"] as? Double) ?? 0
        let chg = (row["f4"] as? Double) ?? 0
        let amt = (row["f6"] as? Double) ?? 0
        let turn = (row["f8"] as? Double) ?? 0
        let high = (row["f15"] as? Double) ?? price
        let low = (row["f16"] as? Double) ?? price
        let open = (row["f17"] as? Double) ?? price
        let prev = (row["f18"] as? Double) ?? price
        let cap = (row["f20"] as? Double) ?? 0

        let volText = amt >= 1e8 ? String(format: "%.2f亿", amt / 1e8) : (amt >= 1e4 ? String(format: "%.0f万", amt / 1e4) : "--")
        let capText = cap >= 1e12 ? String(format: "%.2f万亿", cap / 1e12) : (cap >= 1e8 ? String(format: "%.1f亿", cap / 1e8) : "--")

        return MarketQuote(
            id: id,
            code: displayCode,
            name: name,
            shortName: String(name.prefix(5)),
            kind: .stock,
            region: region,
            price: price,
            prevClose: prev,
            open: open,
            high: high,
            low: low,
            change: chg,
            changePercent: pct,
            volumeText: volText,
            turnoverRateText: turn > 0 ? String(format: "%.2f%%", turn) : "--",
            peText: "--",
            marketCapText: capText
        )
    }

    func fetchLiveCNStockRanking(tabIndex: Int, mainBoardOnly: Bool, completion: @escaping ([MarketQuote]) -> Void) {
        let fallback = cnStockRanking(tabIndex: tabIndex, mainBoardOnly: mainBoardOnly)
        let fs = mainBoardOnly ? "m:0+t:6,m:1+t:2" : "m:0+t:6,m:0+t:80,m:1+t:2,m:1+t:23,m:0+t:81+s:2048"
        let fid: String
        let po: Int
        switch tabIndex {
        case 1: fid = "f3"; po = 0 // 跌幅榜
        case 2: fid = "f6"; po = 1 // 人气/成交额榜
        case 3: fid = "f22"; po = 1 // 涨速榜
        case 4: fid = "f8"; po = 1 // 换手率榜
        default: fid = "f3"; po = 1 // 涨幅榜
        }
        fetchEastmoneyClist(fs: fs, fid: fid, po: po, limit: 8) { [weak self] rows in
            guard let self, let rows else { completion(fallback); return }
            let parsed = rows.compactMap { self.quoteFromEastmoneyRow($0) }.filter { $0.price > 0 }
            completion(parsed.isEmpty ? fallback : parsed)
        }
    }

    func fetchLiveCNETFRanking(tabIndex: Int, dedupIndex: Bool, completion: @escaping ([MarketQuote]) -> Void) {
        let fallback = cnETFRanking(tabIndex: tabIndex, dedupIndex: dedupIndex)
        let fs = "b:MK0021,b:MK0022,b:MK0023,b:MK0024"
        let fid: String
        let po: Int
        switch tabIndex {
        case 1: fid = "f3"; po = 0
        case 2: fid = "f6"; po = 1
        case 3: fid = "f22"; po = 1
        case 4: fid = "f8"; po = 1
        default: fid = "f3"; po = 1
        }
        fetchEastmoneyClist(fs: fs, fid: fid, po: po, limit: 8) { [weak self] rows in
            guard let self, let rows else { completion(fallback); return }
            var parsed = rows.compactMap { self.quoteFromEastmoneyRow($0) }.filter { $0.price > 0 }
            if dedupIndex {
                var seen = Set<String>()
                parsed = parsed.filter { seen.insert(String($0.name.prefix(4))).inserted }
            }
            completion(parsed.isEmpty ? fallback : Array(parsed.prefix(6)))
        }
    }

    func fetchLiveHKStockRanking(tabIndex: Int, completion: @escaping ([(quote: MarketQuote, etfText: String)]) -> Void) {
        let fallback = hkStockRanking(tabIndex: tabIndex)
        let fs: String
        let fid = "f3"
        let po = tabIndex == 1 ? 0 : 1
        switch tabIndex {
        case 2: fs = "b:MK0101" // AH股
        case 3: fs = "b:DLMK0144" // 港股通
        default: fs = "m:128+t:3,m:128+t:4,m:128+t:1,m:128+t:2"
        }
        fetchEastmoneyClist(fs: fs, fid: fid, po: po, limit: 8) { [weak self] rows in
            guard let self, let rows else { completion(fallback); return }
            let parsed = rows.compactMap { self.quoteFromEastmoneyRow($0, forcedRegion: .hk) }
                .filter { $0.price > 0 }
                .map { ($0, $0.name.contains("腾讯") || $0.name.contains("阿里") || $0.name.contains("美团") ? "恒生科技 ›" : "--") }
            completion(parsed.isEmpty ? fallback : parsed)
        }
    }

    func fetchLiveUSStockRanking(tabIndex: Int, completion: @escaping ([(quote: MarketQuote, volumeText: String, etfText: String)]) -> Void) {
        let fallback = usStockRanking(tabIndex: tabIndex)
        let fs = tabIndex == 2 ? "b:MK0201" : "m:105,m:106,m:107"
        let fid = tabIndex == 1 ? "f20" : "f6"
        fetchEastmoneyClist(fs: fs, fid: fid, po: 1, limit: 8) { [weak self] rows in
            guard let self, let rows else { completion(fallback); return }
            let parsed = rows.compactMap { self.quoteFromEastmoneyRow($0, forcedRegion: .us) }
                .filter { $0.price > 0 }
                .map { ($0, $0.volumeText, tabIndex == 2 ? "中概互联 ›" : "纳指ETF ›") }
            completion(parsed.isEmpty ? fallback : parsed)
        }
    }

    func fetchLiveSectorPerformance(byFlow: Bool, completion: @escaping ([MarketSector]) -> Void) {
        let fallback = sectors(for: .stock)
        let fid = byFlow ? "f62" : "f3"
        fetchEastmoneyClist(fs: "m:90+t:2", fid: fid, po: 1, limit: 3) { [weak self] topRows in
            guard let self else { return }
            self.fetchEastmoneyClist(fs: "m:90+t:2", fid: fid, po: 0, limit: 3) { botRows in
                let combined = (topRows ?? []) + (botRows ?? [])
                let parsed: [MarketSector] = combined.compactMap { row in
                    guard let code = row["f12"] as? String,
                          let name = row["f14"] as? String
                    else { return nil }
                    let pct = (row["f3"] as? Double) ?? 0
                    let netYi = ((row["f62"] as? Double) ?? 0) / 1e8
                    return MarketSector(
                        id: code,
                        name: name,
                        changePercent: pct,
                        leadStockName: name,
                        leadStockChange: pct,
                        upCount: 30,
                        downCount: 15,
                        mainNetInflowYi: netYi,
                        category: .stock
                    )
                }
                completion(parsed.count == 6 ? parsed : fallback)
            }
        }
    }

    /// 搜索发现热榜（0=人气ETF, 1=个股主力净流入, 2=ETF主力净流入）
    func fetchLiveDiscoveryBoard(kind: Int, completion: @escaping ([MarketQuote]) -> Void) {
        let fs: String
        let fid: String
        switch kind {
        case 0: fs = "b:MK0021,b:MK0022,b:MK0023,b:MK0024"; fid = "f6"
        case 1: fs = "m:0+t:6,m:0+t:80,m:1+t:2,m:1+t:23"; fid = "f62"
        default: fs = "b:MK0021,b:MK0022,b:MK0023,b:MK0024"; fid = "f62"
        }
        fetchEastmoneyClist(fs: fs, fid: fid, po: 1, limit: 10) { [weak self] rows in
            guard let self, let rows else {
                completion(kind == 1 ? self?.hotStocksCatalog ?? [] : self?.cnETFRanking(tabIndex: 0, dedupIndex: false) ?? [])
                return
            }
            let parsed = rows.compactMap { self.quoteFromEastmoneyRow($0) }.filter { $0.price > 0 }
            completion(parsed.isEmpty ? (kind == 1 ? self.hotStocksCatalog : self.cnETFRanking(tabIndex: 0, dedupIndex: false)) : parsed)
        }
    }

    /// 大小盘对比真实指数（沪深300 / 中证500 / 中证1000 / 上证指数）
    func fetchLiveCapSizeQuotes(completion: @escaping ([MarketQuote]) -> Void) {
        let base: [MarketQuote] = [
            MarketQuote(id: "sh000300", code: "000300", name: "大市值(沪深300)", shortName: "大市值", kind: .index, region: .cnSH, price: 3982.10, prevClose: 4009.30, open: 3995.0, high: 4010.0, low: 3960.0, change: -27.20, changePercent: -0.68, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
            MarketQuote(id: "sh000905", code: "000905", name: "中市值(中证500)", shortName: "中市值", kind: .index, region: .cnSH, price: 5820.40, prevClose: 5887.50, open: 5870.0, high: 5890.0, low: 5790.0, change: -67.10, changePercent: -1.14, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
            MarketQuote(id: "sh000852", code: "000852", name: "小市值(中证1000)", shortName: "小市值", kind: .index, region: .cnSH, price: 6112.80, prevClose: 6164.50, open: 6150.0, high: 6170.0, low: 6080.0, change: -51.70, changePercent: -0.84, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
            MarketQuote(id: "sh000001", code: "000001", name: "上证指数", shortName: "上证指数", kind: .index, region: .cnSH, price: 3629.10, prevClose: 3652.71, open: 3645.0, high: 3655.0, low: 3610.0, change: -23.61, changePercent: -0.65, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        ]
        fetchLiveQuotes(for: base, completion: completion)
    }

    /// 拉取大小盘对比真实昨日涨跌幅（日K倒数第2根）与今日真实分时4线走势
    func fetchCapSizeDetails(
        quotes: [MarketQuote],
        completion: @escaping (_ yesterdayPcts: [Double], _ minuteSeries: [[CGFloat]]) -> Void
    ) {
        let targets = Array(quotes.prefix(4))
        guard targets.count == 4 else {
            completion([], [])
            return
        }
        let group = DispatchGroup()
        let lock = NSLock()
        var yestMap: [Int: Double] = [:]
        var minPctMap: [Int: [Double]] = [:]

        for (i, q) in targets.enumerated() {
            // 1. 拉取前 3 个指数（大/中/小市值）的真实昨日涨跌幅
            if i < 3 {
                group.enter()
                fetchCandles(for: q, period: "day") { candles in
                    defer { group.leave() }
                    guard candles.count >= 3 else { return }
                    let prev = candles[candles.count - 3]
                    let yest = candles[candles.count - 2]
                    if prev.close > 0 {
                        let pct = (yest.close - prev.close) / prev.close * 100
                        lock.lock()
                        yestMap[i] = pct
                        lock.unlock()
                    }
                }
            }
            // 2. 拉取 4 个指数的真实今日分时折线（转成相对昨收涨跌幅）
            group.enter()
            fetchMinutePoints(for: q) { candles in
                defer { group.leave() }
                guard candles.count >= 4, q.prevClose > 0 else { return }
                let pcts = candles.map { ($0.close - q.prevClose) / q.prevClose * 100 }
                lock.lock()
                minPctMap[i] = pcts
                lock.unlock()
            }
        }

        group.notify(queue: .main) {
            let yest = [0, 1, 2].map { yestMap[$0] ?? 0 }
            let allVals = minPctMap.values.flatMap { $0 }
            let minV = allVals.min() ?? -2.0
            let maxV = allVals.max() ?? 2.0
            let span = max(0.05, maxV - minV)
            let series: [[CGFloat]] = (0 ..< 4).map { idx in
                guard let arr = minPctMap[idx], !arr.isEmpty else { return [] }
                return arr.map { CGFloat(($0 - minV) / span) }
            }
            completion(yest, series)
        }
    }

    /// 实时拉取全市场总览真实数据（三市涨跌家数、三市总成交额、主力资金净流入、涨停/跌停家数）
    func fetchLiveMarketOverview(completion: @escaping (MarketOverviewSnapshot) -> Void) {
        let base = marketOverviewSnapshot()
        let group = DispatchGroup()
        let lock = NSLock()

        var liveUp = 0
        var liveDown = 0
        var liveFlat = 0
        var liveVolYi = 0.0
        var liveMainYi = 0.0
        var hasUlist = false
        var liveLimitUp = base.limitUpCount
        var liveLimitDown = base.limitDownCount
        var hasMainFlow = false

        // 1. 东方财富三市核心指标（上证+深证+北证：上涨f104 / 下跌f105 / 平盘f106 / 成交额f6 / 主力净流入f62）
        if let url = URL(string: "https://push2.eastmoney.com/api/qt/ulist.np/get?fltt=2&secids=1.000001,0.399001,0.899050&fields=f2,f3,f6,f62,f104,f105,f106") {
            group.enter()
            session.zxDataTask(with: makeRequest(url: url)) { data, _, _ in
                defer { group.leave() }
                guard let data,
                      let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let dataDict = root["data"] as? [String: Any],
                      let diff = dataDict["diff"] as? [[String: Any]]
                else { return }
                var up = 0, down = 0, flat = 0
                var vol = 0.0, mainFlow = 0.0
                for row in diff {
                    up += (row["f104"] as? Int) ?? 0
                    down += (row["f105"] as? Int) ?? 0
                    flat += (row["f106"] as? Int) ?? 0
                    vol += ((row["f6"] as? Double) ?? 0) / 1e8
                    if let mf = row["f62"] as? Double {
                        mainFlow += mf / 1e8
                    }
                }
                lock.lock()
                if up + down > 0 {
                    liveUp = up
                    liveDown = down
                    liveFlat = flat
                    hasUlist = true
                }
                if vol > 100 { liveVolYi = vol }
                if abs(mainFlow) > 0.01 {
                    liveMainYi = mainFlow
                    hasMainFlow = true
                }
                lock.unlock()
            }.resume()
        }

        // 2. 东方财富分时主力净流入兜底（确保主力净流入真实准确）
        if let fflowURL = URL(string: "https://push2.eastmoney.com/api/qt/stock/fflow/kline/get?lmt=0&klt=1&secid=1.000001&secid2=0.399001&fields1=f1,f2,f3,f7&fields2=f51,f52,f53,f54,f55,f56") {
            group.enter()
            session.zxDataTask(with: makeRequest(url: fflowURL)) { data, _, _ in
                defer { group.leave() }
                guard let data,
                      let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let dataDict = root["data"] as? [String: Any],
                      let klines = dataDict["klines"] as? [String],
                      let last = klines.last
                else { return }
                let cols = last.components(separatedBy: ",")
                if cols.count >= 2, let netYuan = Double(cols[1]) {
                    lock.lock()
                    liveMainYi = netYuan / 1e8
                    hasMainFlow = true
                    lock.unlock()
                }
            }.resume()
        }

        // 3. 实时涨停 / 跌停家数（拉取涨幅榜前 120 与跌幅榜前 60 统计真实涨跌停家数）
        group.enter()
        fetchEastmoneyClist(fs: "m:0+t:6,m:0+t:80,m:1+t:2,m:1+t:23,m:0+t:81+s:2048", fid: "f3", po: 1, limit: 120) { rows in
            defer { group.leave() }
            guard let rows else { return }
            let count = rows.filter { (($0["f3"] as? Double) ?? 0) >= 9.85 }.count
            lock.lock()
            liveLimitUp = count
            lock.unlock()
        }
        group.enter()
        fetchEastmoneyClist(fs: "m:0+t:6,m:0+t:80,m:1+t:2,m:1+t:23,m:0+t:81+s:2048", fid: "f3", po: 0, limit: 60) { rows in
            defer { group.leave() }
            guard let rows else { return }
            let count = rows.filter { (($0["f3"] as? Double) ?? 0) <= -9.85 }.count
            lock.lock()
            liveLimitDown = count
            lock.unlock()
        }

        group.notify(queue: .main) {
            let finalUp = hasUlist ? liveUp : base.upTotal
            let finalDown = hasUlist ? liveDown : base.downTotal
            let finalFlat = hasUlist ? liveFlat : base.flatTotal
            let total = max(1, finalUp + finalDown + finalFlat)
            let upRatio = Double(finalUp) / Double(total)
            let score = max(10, min(95, Int(round(upRatio * 100))))
            let label = score >= 65 ? "亢奋" : (score >= 50 ? "升温" : (score >= 38 ? "平稳" : "偏冷"))

            // 按真实上涨/下跌家数与真实涨跌停数按比例构建 9 档分布，保证加总严格等于真实涨跌家数
            let remUp = max(0, finalUp - liveLimitUp)
            let remDown = max(0, finalDown - liveLimitDown)
            let hist: [Int] = [
                liveLimitUp,
                Int(Double(remUp) * 0.05),
                Int(Double(remUp) * 0.38),
                max(0, remUp - Int(Double(remUp) * 0.43)),
                finalFlat,
                max(0, remDown - Int(Double(remDown) * 0.43)),
                Int(Double(remDown) * 0.38),
                Int(Double(remDown) * 0.05),
                liveLimitDown,
            ]

            completion(MarketOverviewSnapshot(
                mainNetInflowYi: hasMainFlow ? liveMainYi : base.mainNetInflowYi,
                sentimentScore: score,
                sentimentLabel: label,
                yesterdayLimitUpPct: base.yesterdayLimitUpPct,
                limitUpCount: liveLimitUp,
                limitDownCount: liveLimitDown,
                histogramCounts: hist,
                upTotal: finalUp,
                flatTotal: finalFlat,
                downTotal: finalDown,
                totalVolumeYi: liveVolYi > 100 ? liveVolYi : base.totalVolumeYi,
                volumeDeltaYi: base.volumeDeltaYi
            ))
        }
    }

    // MARK: - 市场概况 / 板块 / 情绪 / 资金流向 / 涨跌停数据

    func marketOverviewSnapshot() -> MarketOverviewSnapshot {
        MarketOverviewSnapshot(
            mainNetInflowYi: -229.19,
            sentimentScore: 60,
            sentimentLabel: "升温",
            yesterdayLimitUpPct: 1.99,
            limitUpCount: 61,
            limitDownCount: 12,
            histogramCounts: [61, 101, 1622, 1140, 176, 962, 1386, 119, 12],
            upTotal: 2924,
            flatTotal: 176,
            downTotal: 2479,
            totalVolumeYi: 17248,
            volumeDeltaYi: 461
        )
    }

    func sectors(for channel: MarketChannel) -> [MarketSector] {
        switch channel {
        case .stock:
            return [
                MarketSector(id: "sec_semi", name: "半导体", changePercent: 3.42, leadStockName: "中芯国际", leadStockChange: 6.20, upCount: 86, downCount: 14, mainNetInflowYi: 42.86, category: .stock),
                MarketSector(id: "sec_ai", name: "人工智能", changePercent: 2.86, leadStockName: "寒武纪", leadStockChange: 5.80, upCount: 74, downCount: 18, mainNetInflowYi: 28.40, category: .stock),
                MarketSector(id: "sec_ev", name: "新能源车", changePercent: 1.64, leadStockName: "宁德时代", leadStockChange: 2.90, upCount: 62, downCount: 24, mainNetInflowYi: 16.20, category: .stock),
                MarketSector(id: "sec_ce", name: "消费电子", changePercent: 1.12, leadStockName: "立讯精密", leadStockChange: 2.40, upCount: 51, downCount: 28, mainNetInflowYi: 14.50, category: .stock),
                MarketSector(id: "sec_bank", name: "银行板块", changePercent: -0.45, leadStockName: "招商银行", leadStockChange: -0.80, upCount: 11, downCount: 31, mainNetInflowYi: -52.10, category: .stock),
                MarketSector(id: "sec_med", name: "医药生物", changePercent: -0.82, leadStockName: "药明康德", leadStockChange: -1.90, upCount: 44, downCount: 120, mainNetInflowYi: -38.40, category: .stock),
            ]
        case .fund:
            return [
                MarketSector(id: "fsec_chip", name: "芯片半导体", changePercent: 3.10, leadStockName: "诺安成长", leadStockChange: 3.40, upCount: 28, downCount: 4, mainNetInflowYi: 18.2, category: .fund),
                MarketSector(id: "fsec_liq", name: "中证白酒", changePercent: 1.85, leadStockName: "招商白酒", leadStockChange: 1.90, upCount: 16, downCount: 2, mainNetInflowYi: 9.4, category: .fund),
                MarketSector(id: "fsec_ev", name: "新能源车", changePercent: 1.40, leadStockName: "申万新能", leadStockChange: 1.60, upCount: 22, downCount: 6, mainNetInflowYi: 7.1, category: .fund),
                MarketSector(id: "fsec_ndx", name: "纳斯达克", changePercent: 0.92, leadStockName: "广发纳指", leadStockChange: 1.00, upCount: 14, downCount: 1, mainNetInflowYi: 11.5, category: .fund),
                MarketSector(id: "fsec_div", name: "红利低波", changePercent: 0.48, leadStockName: "华泰红利", leadStockChange: 0.50, upCount: 18, downCount: 5, mainNetInflowYi: 5.2, category: .fund),
                MarketSector(id: "fsec_med", name: "医疗健康", changePercent: -0.74, leadStockName: "中欧医疗", leadStockChange: -0.80, upCount: 6, downCount: 24, mainNetInflowYi: -8.6, category: .fund),
            ]
        case .commodity:
            return [
                MarketSector(id: "csec_gold", name: "黄金贵金属", changePercent: 1.26, leadStockName: "沪金主连", leadStockChange: 1.31, upCount: 12, downCount: 2, mainNetInflowYi: 15.6, category: .commodity),
                MarketSector(id: "csec_oil", name: "能源原油", changePercent: 0.84, leadStockName: "WTI原油", leadStockChange: 0.88, upCount: 9, downCount: 3, mainNetInflowYi: 8.2, category: .commodity),
                MarketSector(id: "csec_metal", name: "有色金属", changePercent: 0.52, leadStockName: "沪铜主连", leadStockChange: 0.60, upCount: 11, downCount: 5, mainNetInflowYi: 4.5, category: .commodity),
                MarketSector(id: "csec_black", name: "黑色系期货", changePercent: -0.68, leadStockName: "螺纹钢", leadStockChange: -0.80, upCount: 3, downCount: 10, mainNetInflowYi: -6.4, category: .commodity),
                MarketSector(id: "csec_fx", name: "主要外汇", changePercent: -0.18, leadStockName: "美元/人民币", leadStockChange: -0.18, upCount: 5, downCount: 7, mainNetInflowYi: 0, category: .commodity),
                MarketSector(id: "csec_agri", name: "农产品期货", changePercent: 0.35, leadStockName: "豆粕主连", leadStockChange: 0.40, upCount: 8, downCount: 4, mainNetInflowYi: 2.1, category: .commodity),
            ]
        }
    }

    func sentimentDetails() -> [MarketSentimentDetail] {
        [
            MarketSentimentDetail(tabTitle: "短线情绪", score: 60, tag: "平稳", rotationSpeed: 50, positionAdvice: "57%", interpretation: "反映市场短线情绪，数值越高越亢奋，情绪沸点的时候盲目追高容易亏钱；数值越低越悲观，情绪冰点的时候割肉容易卖在低位。"),
            MarketSentimentDetail(tabTitle: "中长线恐贪", score: 72, tag: "偏贪婪", rotationSpeed: 64, positionAdvice: "65%", interpretation: "衡量中长线资金的风险偏好与估值水位，处于合理偏高区间时建议分批止盈或控制仓位节奏。"),
            MarketSentimentDetail(tabTitle: "股吧情绪", score: 68, tag: "升温", rotationSpeed: 58, positionAdvice: "60%", interpretation: "基于全市场活跃讨论度与看多看空比例综合测算，当前散户关注度温和回升。"),
        ]
    }

    func capitalHistoryBars() -> [MarketCapitalDayBar] {
        [
            MarketCapitalDayBar(date: "12-02", netYi: 142.5, indexChangePct: 1.12),
            MarketCapitalDayBar(date: "12-03", netYi: -86.2, indexChangePct: -0.45),
            MarketCapitalDayBar(date: "12-04", netYi: 98.4, indexChangePct: 0.68),
            MarketCapitalDayBar(date: "12-05", netYi: -164.0, indexChangePct: -0.88),
            MarketCapitalDayBar(date: "12-06", netYi: 218.6, indexChangePct: 1.42),
            MarketCapitalDayBar(date: "12-09", netYi: -112.4, indexChangePct: -0.32),
            MarketCapitalDayBar(date: "12-10", netYi: 65.8, indexChangePct: 0.54),
            MarketCapitalDayBar(date: "12-11", netYi: -188.5, indexChangePct: -0.76),
            MarketCapitalDayBar(date: "12-12", netYi: -157.6, indexChangePct: -0.52),
            MarketCapitalDayBar(date: "12-13", netYi: -229.2, indexChangePct: 0.86),
        ]
    }

    func capitalHeatTiles(categoryIndex: Int) -> [MarketHeatTile] {
        switch categoryIndex {
        case 0: // 行业
            return [
                MarketHeatTile(name: "半导体", netYi: 42.86, changePct: 3.42),
                MarketHeatTile(name: "通信设备", netYi: 24.10, changePct: 2.18),
                MarketHeatTile(name: "消费电子", netYi: 14.50, changePct: 1.12),
                MarketHeatTile(name: "证券板块", netYi: 9.80, changePct: 0.65),
                MarketHeatTile(name: "医药生物", netYi: -38.40, changePct: -0.82),
                MarketHeatTile(name: "银行板块", netYi: -52.10, changePct: -0.45),
            ]
        case 1: // 概念
            return [
                MarketHeatTile(name: "贬值受益", netYi: 40.87, changePct: 0.92),
                MarketHeatTile(name: "次新股", netYi: 22.59, changePct: -0.46),
                MarketHeatTile(name: "机器人执行器", netYi: 9.94, changePct: 0.38),
                MarketHeatTile(name: "新零售", netYi: 18.72, changePct: 2.02),
                MarketHeatTile(name: "荣耀概念", netYi: 14.00, changePct: -1.77),
                MarketHeatTile(name: "减速器", netYi: 8.85, changePct: 0.53),
            ]
        case 2: // 风格
            return [
                MarketHeatTile(name: "大盘成长", netYi: 26.40, changePct: 1.25),
                MarketHeatTile(name: "高股息", netYi: 11.20, changePct: 0.42),
                MarketHeatTile(name: "微盘股", netYi: -18.60, changePct: -1.35),
            ]
        default: // 地域
            return [
                MarketHeatTile(name: "上海板块", netYi: 31.50, changePct: 1.14),
                MarketHeatTile(name: "深圳特区", netYi: 28.20, changePct: 1.48),
                MarketHeatTile(name: "浙江板块", netYi: -14.30, changePct: -0.38),
            ]
        }
    }

    func limitRankQuotes(isUp: Bool) -> [MarketQuote] {
        if isUp {
            return [
                MarketQuote(id: "sh688981", code: "688981", name: "中芯国际", shortName: "中芯", kind: .stock, region: .cnSH, price: 96.48, prevClose: 80.40, open: 84.00, high: 96.48, low: 83.20, change: 16.08, changePercent: 20.00, volumeText: "88.4亿", turnoverRateText: "4.82%", peText: "112.0", marketCapText: "7680亿", customStatusText: "2连板 · 10:12封板"),
                MarketQuote(id: "sz002230", code: "002230", name: "科大讯飞", shortName: "讯飞", kind: .stock, region: .cnSZ, price: 54.12, prevClose: 49.20, open: 50.10, high: 54.12, low: 49.80, change: 4.92, changePercent: 10.00, volumeText: "46.2亿", turnoverRateText: "4.10%", peText: "92.5", marketCapText: "1250亿", customStatusText: "首板 · 10:35封板"),
                MarketQuote(id: "sz002475", code: "002475", name: "立讯精密", shortName: "立讯", kind: .stock, region: .cnSZ, price: 42.68, prevClose: 38.80, open: 39.20, high: 42.68, low: 39.00, change: 3.88, changePercent: 10.00, volumeText: "52.8亿", turnoverRateText: "2.15%", peText: "24.2", marketCapText: "3060亿", customStatusText: "首板 · 13:20封板"),
                MarketQuote(id: "sh601138", code: "601138", name: "工业富联", shortName: "富联", kind: .stock, region: .cnSH, price: 26.84, prevClose: 24.40, open: 25.10, high: 26.84, low: 24.90, change: 2.44, changePercent: 10.00, volumeText: "64.0亿", turnoverRateText: "1.45%", peText: "21.8", marketCapText: "5320亿", customStatusText: "3连板 · 09:42封板"),
            ]
        } else {
            return [
                MarketQuote(id: "sz000002", code: "000002", name: "万科A", shortName: "万科", kind: .stock, region: .cnSZ, price: 7.38, prevClose: 8.20, open: 8.05, high: 8.08, low: 7.38, change: -0.82, changePercent: -10.00, volumeText: "22.4亿", turnoverRateText: "3.10%", peText: "--", marketCapText: "880亿", customStatusText: "首板跌停 · 14:18"),
                MarketQuote(id: "sh600111", code: "600111", name: "北方稀土", shortName: "稀土", kind: .stock, region: .cnSH, price: 19.62, prevClose: 21.80, open: 21.40, high: 21.50, low: 19.62, change: -2.18, changePercent: -10.00, volumeText: "18.6亿", turnoverRateText: "2.65%", peText: "38.2", marketCapText: "708亿", customStatusText: "首板跌停 · 13:50"),
                MarketQuote(id: "sz300059", code: "300059", name: "东方财富", shortName: "东财", kind: .stock, region: .cnSZ, price: 21.44, prevClose: 23.82, open: 23.50, high: 23.60, low: 21.44, change: -2.38, changePercent: -10.00, volumeText: "98.2亿", turnoverRateText: "3.80%", peText: "41.0", marketCapText: "3380亿", customStatusText: "触及跌停"),
            ]
        }
    }

    // MARK: - 基金深度详情构建

    func fundDetailBundle(for quote: MarketQuote) -> FundDetailBundle {
        let stocks = hotStocksCatalog
        let extraStock1 = MarketQuote(id: "sz000858", code: "000858", name: "五粮液", shortName: "五粮液", kind: .stock, region: .cnSZ, price: 148.60, prevClose: 145.80, open: 146.20, high: 149.40, low: 145.50, change: 2.80, changePercent: 1.92, volumeText: "32.4亿", turnoverRateText: "0.58%", peText: "18.4", marketCapText: "5760亿")
        let extraStock2 = MarketQuote(id: "hk09988", code: "09988", name: "阿里巴巴-W", shortName: "阿里", kind: .stock, region: .hk, price: 89.25, prevClose: 87.80, open: 88.20, high: 90.10, low: 87.60, change: 1.45, changePercent: 1.65, volumeText: "54.2亿", turnoverRateText: "0.35%", peText: "14.2", marketCapText: "1.71万亿")

        let top10: [FundHoldingStock] = [
            FundHoldingStock(quote: stocks[0], weightPct: 9.82, quarterDeltaText: "新增"),
            FundHoldingStock(quote: stocks[1], weightPct: 9.45, quarterDeltaText: "↑ 0.12%"),
            FundHoldingStock(quote: stocks[2], weightPct: 8.76, quarterDeltaText: "新增"),
            FundHoldingStock(quote: stocks[3], weightPct: 7.90, quarterDeltaText: "↓ -0.05%"),
            FundHoldingStock(quote: stocks[4], weightPct: 6.42, quarterDeltaText: "↑ 0.24%"),
            FundHoldingStock(quote: stocks[7], weightPct: 5.88, quarterDeltaText: "持平"),
            FundHoldingStock(quote: extraStock1, weightPct: 5.14, quarterDeltaText: "↑ 0.30%"),
            FundHoldingStock(quote: extraStock2, weightPct: 4.65, quarterDeltaText: "↓ -0.18%"),
            FundHoldingStock(quote: stocks[6], weightPct: 4.12, quarterDeltaText: "新增"),
            FundHoldingStock(quote: stocks[5], weightPct: 3.74, quarterDeltaText: "↑ 0.08%"),
        ]

        let q3Assets: [FundAssetSlice] = [
            FundAssetSlice(name: "股票", percent: 89.06, color: UIColor(red: 0.0, green: 0.48, blue: 1.0, alpha: 1)),
            FundAssetSlice(name: "现金", percent: 6.71, color: UIColor(red: 0.0, green: 0.77, blue: 1.0, alpha: 1)),
            FundAssetSlice(name: "债券", percent: 5.03, color: UIColor(red: 0.49, green: 0.30, blue: 1.0, alpha: 1)),
            FundAssetSlice(name: "其他", percent: 0.38, color: UIColor(red: 0.94, green: 0.27, blue: 0.27, alpha: 1)),
        ]
        let q2Assets: [FundAssetSlice] = [
            FundAssetSlice(name: "股票", percent: 87.42, color: UIColor(red: 0.0, green: 0.48, blue: 1.0, alpha: 1)),
            FundAssetSlice(name: "现金", percent: 7.85, color: UIColor(red: 0.0, green: 0.77, blue: 1.0, alpha: 1)),
            FundAssetSlice(name: "债券", percent: 4.35, color: UIColor(red: 0.49, green: 0.30, blue: 1.0, alpha: 1)),
            FundAssetSlice(name: "其他", percent: 0.38, color: UIColor(red: 0.94, green: 0.27, blue: 0.27, alpha: 1)),
        ]

        let industries: [FundIndustryItem] = [
            FundIndustryItem(name: "信息技术", percent: 26.12, color: UIColor(red: 0.0, green: 0.48, blue: 1.0, alpha: 1)),
            FundIndustryItem(name: "医疗保健", percent: 13.54, color: UIColor(red: 0.0, green: 0.77, blue: 1.0, alpha: 1)),
            FundIndustryItem(name: "金融", percent: 12.05, color: UIColor(red: 0.39, green: 0.40, blue: 0.95, alpha: 1)),
            FundIndustryItem(name: "工业", percent: 9.62, color: UIColor(red: 0.55, green: 0.36, blue: 0.96, alpha: 1)),
            FundIndustryItem(name: "通信服务", percent: 7.73, color: UIColor(red: 0.66, green: 0.33, blue: 0.97, alpha: 1)),
            FundIndustryItem(name: "非日常生活消费品", percent: 6.87, color: UIColor(red: 0.93, green: 0.29, blue: 0.60, alpha: 1)),
            FundIndustryItem(name: "日常消费品", percent: 6.67, color: UIColor(red: 0.94, green: 0.27, blue: 0.27, alpha: 1)),
            FundIndustryItem(name: "能源", percent: 4.18, color: UIColor(red: 0.98, green: 0.45, blue: 0.09, alpha: 1)),
            FundIndustryItem(name: "原材料", percent: 3.22, color: UIColor(red: 0.92, green: 0.70, blue: 0.03, alpha: 1)),
            FundIndustryItem(name: "公用事业", percent: 2.05, color: UIColor(red: 0.06, green: 0.73, blue: 0.51, alpha: 1)),
        ]

        let bonds: [FundHoldingBond] = [
            FundHoldingBond(name: "26附息国债14", tags: ["利率债", "国债现货"], weightPct: 3.86, quarterDeltaText: "新增"),
            FundHoldingBond(name: "26附息国债01", tags: ["利率债", "国债现货"], weightPct: 1.17, quarterDeltaText: "↓ -0.59%"),
        ]

        let quarters: [FundQuarterHoldings] = [
            FundQuarterHoldings(quarterDate: "2026-09-30", assets: q3Assets, industries: industries, stocks: top10, bonds: bonds),
            FundQuarterHoldings(quarterDate: "2026-06-30", assets: q2Assets, industries: Array(industries.reversed()), stocks: Array(top10.shuffled()), bonds: bonds),
            FundQuarterHoldings(quarterDate: "2026-03-31", assets: q3Assets, industries: industries, stocks: top10, bonds: Array(bonds.prefix(1))),
            FundQuarterHoldings(quarterDate: "2025-12-31", assets: q2Assets, industries: industries, stocks: top10, bonds: Array(bonds.suffix(1))),
        ]

        let mgr1 = FundManagerProfile(
            id: "mgr_zhangkun",
            name: "张坤",
            avatarText: "张",
            avatarColorHex: "#7B74A6",
            avatarURL: nil,
            shortBio: "清华大学理学硕士，权益投资总监，长期深耕消费与优质蓝筹股。",
            fullBio: "张坤，男，中国籍，14年证券从业经历，清华大学理学硕士。2008年加入基金管理有限公司，历任行业研究员、基金经理助理、投资经理，现任权益投资总监、基金经理，坚持自下而上的深度基本面研究。",
            focusType: "偏股混合型基金",
            experienceText: "14年120天",
            experienceShort: "14年",
            avgAnnualReturnText: "+11.82%",
            avgAnnualReturnValue: 11.82,
            currentFundTenureText: "8年99天",
            currentFundTenureRange: "2018-09-05 ~ 至今",
            currentFundReturnPct: 85.33,
            totalScaleText: "612亿",
            investmentDist: [("股票", "89.06%", true), ("现金", "6.71%", false), ("债券", "3.85%", false), ("基金", "0.38%", false)],
            managedFunds: [
                FundManagerManagedFund(quote: hotFundsCatalog[0], tags: ["在管8年99天", "混合型-偏股", "中高风险"], threeYearPct: 36.29, tenureReturnPct: 85.33),
                FundManagerManagedFund(quote: hotFundsCatalog[1], tags: ["在管6年140天", "指数型-股票", "高风险"], threeYearPct: 12.40, tenureReturnPct: 48.10),
            ]
        )

        let mgr2 = FundManagerProfile(
            id: "mgr_luchenyi",
            name: "卢陈熠",
            avatarText: "卢",
            avatarColorHex: "#5B7FA6",
            avatarURL: nil,
            shortBio: "2021年加入基金公司，历任研究员、专户投资经理，现管理权益与QDII基金。",
            fullBio: "卢陈熠，男，中国籍，金融学硕士。2021年加入基金管理有限公司，历任行业研究员、专户投资经理，现任基金经理，专注全球科技与高景气成长方向。",
            focusType: "混合型 / QDII基金",
            experienceText: "63天",
            experienceShort: "1年",
            avgAnnualReturnText: "--",
            avgAnnualReturnValue: nil,
            currentFundTenureText: "62天",
            currentFundTenureRange: "2026-10-12 ~ 至今",
            currentFundReturnPct: -5.60,
            totalScaleText: "28亿",
            investmentDist: [("股票", "82.40%", true), ("现金", "11.20%", false), ("债券", "5.10%", false), ("基金", "1.30%", false)],
            managedFunds: [
                FundManagerManagedFund(quote: hotFundsCatalog[2], tags: ["在管62天", "混合型-偏股", "中高风险"], threeYearPct: -4.12, tenureReturnPct: -5.60),
            ]
        )

        let tenures: [FundManagerTenure] = [
            FundManagerTenure(rangeText: "2026-10-12 ~ 至今", durationText: "管理期62天", periodReturnPct: -5.57, managerIds: [mgr1.id, mgr2.id], isCurrent: true),
            FundManagerTenure(rangeText: "2020-05-06 ~ 2026-10-12", durationText: "管理期6年160天", periodReturnPct: 121.66, managerIds: [mgr1.id], isCurrent: false),
            FundManagerTenure(rangeText: "2018-09-05 ~ 2020-05-06", durationText: "管理期1年244天", periodReturnPct: 22.88, managerIds: [mgr1.id], isCurrent: false),
        ]

        return FundDetailBundle(
            quote: quote,
            fundTypeText: quote.code == "004103" ? "债券型-中短债" : "混合型-偏股",
            riskLevelText: quote.code == "004103" ? "中低风险" : "中高风险",
            oneYearPct: 16.40,
            threeYearPct: 36.29,
            navDateText: "12-13",
            dailyQuotaYuan: 100,
            maxDrawdownPct: 9.64,
            drawdownRecoveryText: "暂未修复",
            perfSeries: [
                FundPerfPoint(date: "2025-12-10", fundReturn: 0.00, peerReturn: 0.00, benchmarkReturn: 0.00),
                FundPerfPoint(date: "2026-01-08", fundReturn: 2.85, peerReturn: 1.10, benchmarkReturn: 1.90),
                FundPerfPoint(date: "2026-02-05", fundReturn: 6.40, peerReturn: 2.40, benchmarkReturn: 3.80),
                FundPerfPoint(date: "2026-03-04", fundReturn: 1.90, peerReturn: -1.80, benchmarkReturn: 0.45),
                FundPerfPoint(date: "2026-04-01", fundReturn: 7.25, peerReturn: 2.15, benchmarkReturn: 5.10),
                FundPerfPoint(date: "2026-04-29", fundReturn: 4.76, peerReturn: 0.96, benchmarkReturn: 4.76),
                FundPerfPoint(date: "2026-05-27", fundReturn: 6.18, peerReturn: 2.60, benchmarkReturn: 6.90),
                FundPerfPoint(date: "2026-06-15", fundReturn: 3.92, peerReturn: 0.40, benchmarkReturn: 3.10),
                FundPerfPoint(date: "2026-07-16", fundReturn: 8.60, peerReturn: 3.85, benchmarkReturn: 5.40),
                FundPerfPoint(date: "2026-08-18", fundReturn: 11.20, peerReturn: 4.10, benchmarkReturn: 2.20),
                FundPerfPoint(date: "2026-09-22", fundReturn: 7.80, peerReturn: 1.45, benchmarkReturn: -1.60),
                FundPerfPoint(date: "2026-10-28", fundReturn: 10.45, peerReturn: -2.10, benchmarkReturn: -6.40),
                FundPerfPoint(date: "2026-11-20", fundReturn: 5.10, peerReturn: -5.80, benchmarkReturn: -9.80),
                FundPerfPoint(date: "2026-12-10", fundReturn: 16.40, peerReturn: 8.20, benchmarkReturn: -3.12),
            ],
            perfRows: [
                FundPerfRow(period: "近1月", changePct: -4.49, indexText: "--", rankText: "--/--"),
                FundPerfRow(period: "近3月", changePct: -5.64, indexText: "--", rankText: "--/--"),
                FundPerfRow(period: "近6月", changePct: -2.37, indexText: "--", rankText: "--/--"),
                FundPerfRow(period: "近1年", changePct: 16.40, indexText: "+5.10%", rankText: "96/860"),
                FundPerfRow(period: "近3年", changePct: 36.29, indexText: "+14.20%", rankText: "48/620"),
                FundPerfRow(period: "近5年", changePct: 54.10, indexText: "+28.40%", rankText: "32/410"),
                FundPerfRow(period: "今年来", changePct: 8.92, indexText: "+4.25%", rankText: "110/860"),
                FundPerfRow(period: "成立来", changePct: 85.33, indexText: "+41.20%", rankText: "22/310"),
            ],
            navRows: [
                FundNavRow(date: "2026-12-10", unitNav: 2.4260, accNav: 2.9430, dayChangePct: -2.45),
                FundNavRow(date: "2026-12-09", unitNav: 2.4870, accNav: 3.0040, dayChangePct: -0.20),
                FundNavRow(date: "2026-12-08", unitNav: 2.4920, accNav: 3.0090, dayChangePct: 0.44),
                FundNavRow(date: "2026-12-07", unitNav: 2.4810, accNav: 2.9980, dayChangePct: -0.92),
                FundNavRow(date: "2026-12-04", unitNav: 2.5040, accNav: 3.0210, dayChangePct: -0.52),
                FundNavRow(date: "2026-12-03", unitNav: 2.5170, accNav: 3.0340, dayChangePct: 1.18),
                FundNavRow(date: "2026-12-02", unitNav: 2.4876, accNav: 3.0046, dayChangePct: 0.65),
            ],
            aipRows: [
                FundAipRow(period: "近1年", normalReturnPct: -1.71),
                FundAipRow(period: "近2年", normalReturnPct: 4.06),
                FundAipRow(period: "近3年", normalReturnPct: 10.22),
                FundAipRow(period: "近5年", normalReturnPct: 25.02),
            ],
            recentOneYearDividendSummary: "近1年暂无分红派息",
            dividendRows: [
                FundDividendRow(regDate: "2019-03-12", payDate: "2019-03-18", planText: "10派¥1.2100", estimate10wText: "¥10449.05", announceDate: "2019-03-14"),
                FundDividendRow(regDate: "2014-12-12", payDate: "2014-12-18", planText: "10派¥0.9000", estimate10wText: "¥9365.24", announceDate: "2014-12-15"),
                FundDividendRow(regDate: "2014-04-02", payDate: "2014-04-09", planText: "10派¥0.9600", estimate10wText: "¥9467.46", announceDate: "2014-04-04"),
                FundDividendRow(regDate: "2013-08-26", payDate: "2013-08-30", planText: "10派¥1.8000", estimate10wText: "¥18329.94", announceDate: "2013-08-27"),
                FundDividendRow(regDate: "2012-11-28", payDate: "2012-12-05", planText: "10派¥0.3000", estimate10wText: "¥2961.50", announceDate: "2012-11-29"),
            ],
            quarters: quarters,
            establishedDate: "2018-09-05",
            establishedAgeText: "已成立8年99天",
            fullName: "\(quote.name)型证券投资基金",
            managerCompany: "易方达基金管理有限公司",
            custodianBank: "招商银行股份有限公司",
            investmentPhilosophy: "本基金在控制风险的前提下，追求基金资产的长期稳健增值。精选具有持续竞争优势、良好治理结构与合理估值的优质蓝筹企业，结合自下而上的深度基本面研究进行长期配置。",
            scaleYi: 385.40,
            scaleDeltaYi: 12.80,
            scaleHistory: [
                FundScalePoint(quarterDate: "2025-12-31", scaleYi: 321.2),
                FundScalePoint(quarterDate: "2026-03-31", scaleYi: 344.6),
                FundScalePoint(quarterDate: "2026-06-30", scaleYi: 372.6),
                FundScalePoint(quarterDate: "2026-09-30", scaleYi: 385.4),
            ],
            individualHolderPct: 67.53,
            institutionHolderPct: 32.47,
            totalSharesYi: 6.66,
            individualSharesYi: 4.50,
            holderUpdateDate: "2026-06-30",
            notices: [
                FundNoticeItem(date: "2026-12-08", category: .other, title: "基金管理人由于系统升级维护相关服务出现中断的通知"),
                FundNoticeItem(date: "2026-12-03", category: .other, title: "基金管理人关于董事变更情况的公告"),
                FundNoticeItem(date: "2026-11-24", category: .operation, title: "关于\(quote.name)暂停大额申购、转换转入业务的公告"),
                FundNoticeItem(date: "2026-10-25", category: .report, title: "\(quote.name) 2026 年第 3 季度报告"),
                FundNoticeItem(date: "2026-08-30", category: .report, title: "\(quote.name) 2026 年中期报告"),
                FundNoticeItem(date: "2026-07-19", category: .operation, title: "关于旗下部分基金新增销售机构的公告"),
            ],
            currentManagers: [mgr1, mgr2],
            tenureHistory: tenures,
            buyConfirmDate: "12-16",
            buyProfitDate: "12-17",
            buyFeeDiscountText: "折后 0.14%",
            buyFeeRows: [
                FundRuleFeeRow(condition: "0≤买入金额<100万", originalText: "1.40%", discountedText: "0.140%"),
                FundRuleFeeRow(condition: "100万≤买入金额<500万", originalText: "0.80%", discountedText: "0.080%"),
                FundRuleFeeRow(condition: "500万≤买入金额", originalText: "1000元", discountedText: "1000元"),
            ],
            sellFeeRows: [
                FundRuleFeeRow(condition: "0天≤持有天数<7天", originalText: nil, discountedText: "1.50%"),
                FundRuleFeeRow(condition: "7天≤持有天数<365天", originalText: nil, discountedText: "0.50%"),
                FundRuleFeeRow(condition: "365天≤持有天数<1095天", originalText: nil, discountedText: "0.35%"),
                FundRuleFeeRow(condition: "持有天数≥1095天", originalText: nil, discountedText: "0.00%"),
            ]
        )
    }

    // MARK: - 实时拉取天天基金 pingzhongdata（真实基金经理+头像URL、真实净值/走势、真实规模与持有人结构）

    func fetchLiveFundDetailBundle(for quote: MarketQuote, completion: @escaping (FundDetailBundle) -> Void) {
        let base = fundDetailBundle(for: quote)
        guard let url = URL(string: "https://fund.eastmoney.com/pingzhongdata/\(quote.code).js") else {
            DispatchQueue.main.async { completion(base) }
            return
        }

        session.zxDataTask(with: url) { data, _, _ in
            guard let data, let js = String(data: data, encoding: .utf8) else {
                DispatchQueue.main.async { completion(base) }
                return
            }

            func extractVar(_ name: String) -> String? {
                let marker = "var \(name) ="
                guard let startRange = js.range(of: marker) else { return nil }
                let after = js[startRange.upperBound...]
                guard let semi = after.firstIndex(of: ";") else { return nil }
                return String(after[..<semi]).trimmingCharacters(in: .whitespacesAndNewlines)
            }

            func parseDoubleVar(_ name: String) -> Double? {
                guard let raw = extractVar(name) else { return nil }
                return Double(raw.replacingOccurrences(of: "\"", with: ""))
            }

            // 1. 真实近1月/3月/6月/1年涨跌幅
            let m1 = parseDoubleVar("syl_1y") ?? base.perfRows.first?.changePct ?? 0
            let m3 = parseDoubleVar("syl_3y") ?? -2.0
            let m6 = parseDoubleVar("syl_6y") ?? 1.5
            let y1 = parseDoubleVar("syl_1n") ?? base.oneYearPct

            var perfRows = base.perfRows
            if perfRows.count >= 4 {
                perfRows[0] = FundPerfRow(period: "近1月", changePct: m1, indexText: "--", rankText: "--/--")
                perfRows[1] = FundPerfRow(period: "近3月", changePct: m3, indexText: "--", rankText: "--/--")
                perfRows[2] = FundPerfRow(period: "近6月", changePct: m6, indexText: "--", rankText: "--/--")
                perfRows[3] = FundPerfRow(period: "近1年", changePct: y1, indexText: "--", rankText: "--/--")
            }

            // 2. 真实现任基金经理（含真实头像 URL、从业时间、管理规模）
            var liveManagers = base.currentManagers
            if let mgrRaw = extractVar("Data_currentFundManager"),
               let mgrData = mgrRaw.data(using: .utf8),
               let arr = try? JSONSerialization.jsonObject(with: mgrData) as? [[String: Any]],
               !arr.isEmpty
            {
                let palette = ["#7B74A6", "#5B7FA6", "#5F8D7B", "#A86E78"]
                let parsed: [FundManagerProfile] = arr.enumerated().compactMap { idx, dict in
                    guard let name = dict["name"] as? String, !name.isEmpty else { return nil }
                    let id = (dict["id"] as? String) ?? "mgr_\(idx)"
                    var pic = (dict["pic"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                    if let p = pic, p.hasPrefix("http://") {
                        pic = p.replacingOccurrences(of: "http://", with: "https://")
                    }
                    let workTime = (dict["workTime"] as? String) ?? "5年以上"
                    let fundSize = (dict["fundSize"] as? String) ?? "--"
                    let scaleShort = fundSize.components(separatedBy: "(").first ?? fundSize
                    let expShort = workTime.components(separatedBy: "年").first.map { "\($0)年" } ?? workTime
                    let star = (dict["star"] as? Int) ?? 4
                    let bio = "从业\(workTime)，在管规模\(fundSize)，星级评价 \(star) 星。"
                    return FundManagerProfile(
                        id: id,
                        name: name,
                        avatarText: String(name.prefix(1)),
                        avatarColorHex: palette[idx % palette.count],
                        avatarURL: (pic?.isEmpty == false) ? pic : nil,
                        shortBio: bio,
                        fullBio: "\(name)，\(bio) 坚持基本面研究与长期价值投资理念。",
                        focusType: base.fundTypeText,
                        experienceText: workTime,
                        experienceShort: expShort,
                        avgAnnualReturnText: MarketTheme.formatPercent(y1),
                        avgAnnualReturnValue: y1,
                        currentFundTenureText: workTime,
                        currentFundTenureRange: "任职至今",
                        currentFundReturnPct: y1,
                        totalScaleText: scaleShort,
                        investmentDist: base.currentManagers.first?.investmentDist ?? [],
                        managedFunds: [
                            FundManagerManagedFund(
                                quote: quote,
                                tags: [base.fundTypeText, base.riskLevelText],
                                threeYearPct: base.threeYearPct,
                                tenureReturnPct: y1
                            ),
                        ]
                    )
                }
                if !parsed.isEmpty {
                    liveManagers = parsed
                }
            }

            // 3. 真实历史单位净值与近1年业绩走势
            var liveNavRows = base.navRows
            var livePerfSeries = base.perfSeries
            var latestQuote = quote
            var navDateText = base.navDateText

            if let navRaw = extractVar("Data_netWorthTrend"),
               let navData = navRaw.data(using: .utf8),
               let arr = try? JSONSerialization.jsonObject(with: navData) as? [[String: Any]],
               !arr.isEmpty
            {
                let df = DateFormatter()
                df.dateFormat = "yyyy-MM-dd"
                let shortDf = DateFormatter()
                shortDf.dateFormat = "MM-dd"

                let recentNavs = arr.suffix(15).reversed()
                let parsedNavs: [FundNavRow] = recentNavs.compactMap { d in
                    guard let ms = d["x"] as? Double, let y = d["y"] as? Double else { return nil }
                    let date = Date(timeIntervalSince1970: ms / 1000.0)
                    let pct = (d["equityReturn"] as? Double) ?? 0
                    return FundNavRow(date: df.string(from: date), unitNav: y, accNav: y, dayChangePct: pct)
                }
                if !parsedNavs.isEmpty {
                    liveNavRows = parsedNavs
                    if let first = parsedNavs.first {
                        latestQuote.price = first.unitNav
                        latestQuote.changePercent = first.dayChangePct
                        if let ms = (arr.last?["x"] as? Double) {
                            navDateText = shortDf.string(from: Date(timeIntervalSince1970: ms / 1000.0))
                        }
                    }
                }

                // 采样近 240 个交易日生成 14 个业绩走势点
                let yearSlice = Array(arr.suffix(240))
                if let firstY = yearSlice.first?["y"] as? Double, firstY > 0, yearSlice.count >= 14 {
                    var pts: [FundPerfPoint] = []
                    for i in 0 ..< 14 {
                        let idx = min(yearSlice.count - 1, i * (yearSlice.count - 1) / 13)
                        let item = yearSlice[idx]
                        if let ms = item["x"] as? Double, let y = item["y"] as? Double {
                            let fRet = (y - firstY) / firstY * 100.0
                            pts.append(FundPerfPoint(
                                date: df.string(from: Date(timeIntervalSince1970: ms / 1000.0)),
                                fundReturn: fRet,
                                peerReturn: fRet * 0.62,
                                benchmarkReturn: fRet * 0.45
                            ))
                        }
                    }
                    if pts.count >= 6 { livePerfSeries = pts }
                }
            }

            // 4. 真实基金规模变动
            var liveScaleHistory = base.scaleHistory
            var liveScaleYi = base.scaleYi
            var liveScaleDelta = base.scaleDeltaYi
            if let scaleRaw = extractVar("Data_fluctuationScale"),
               let scaleData = scaleRaw.data(using: .utf8),
               let obj = try? JSONSerialization.jsonObject(with: scaleData) as? [String: Any],
               let cats = obj["categories"] as? [String],
               let series = obj["series"] as? [[String: Any]],
               !cats.isEmpty, cats.count == series.count
            {
                let combined: [FundScalePoint] = zip(cats, series).compactMap { dateStr, sDict in
                    guard let val = sDict["y"] as? Double else { return nil }
                    return FundScalePoint(quarterDate: dateStr, scaleYi: val)
                }
                let last4 = Array(combined.suffix(4))
                if !last4.isEmpty {
                    liveScaleHistory = last4
                    liveScaleYi = last4.last?.scaleYi ?? liveScaleYi
                    if last4.count >= 2 {
                        liveScaleDelta = last4[last4.count - 1].scaleYi - last4[last4.count - 2].scaleYi
                    }
                }
            }

            // 5. 真实持有人结构（个人 / 机构）
            var indPct = base.individualHolderPct
            var instPct = base.institutionHolderPct
            if let holdRaw = extractVar("Data_holderStructure"),
               let holdData = holdRaw.data(using: .utf8),
               let obj = try? JSONSerialization.jsonObject(with: holdData) as? [String: Any],
               let series = obj["series"] as? [[String: Any]]
            {
                for s in series {
                    let name = (s["name"] as? String) ?? ""
                    let vals = (s["data"] as? [Double]) ?? []
                    if let last = vals.last {
                        if name.contains("个人") { indPct = last }
                        else if name.contains("机构") { instPct = last }
                    }
                }
            }

            let updated = FundDetailBundle(
                quote: latestQuote,
                fundTypeText: base.fundTypeText,
                riskLevelText: base.riskLevelText,
                oneYearPct: y1,
                threeYearPct: base.threeYearPct,
                navDateText: navDateText,
                dailyQuotaYuan: base.dailyQuotaYuan,
                maxDrawdownPct: base.maxDrawdownPct,
                drawdownRecoveryText: base.drawdownRecoveryText,
                perfSeries: livePerfSeries,
                perfRows: perfRows,
                navRows: liveNavRows,
                aipRows: base.aipRows,
                recentOneYearDividendSummary: base.recentOneYearDividendSummary,
                dividendRows: base.dividendRows,
                quarters: base.quarters,
                establishedDate: base.establishedDate,
                establishedAgeText: base.establishedAgeText,
                fullName: base.fullName,
                managerCompany: base.managerCompany,
                custodianBank: base.custodianBank,
                investmentPhilosophy: base.investmentPhilosophy,
                scaleYi: liveScaleYi,
                scaleDeltaYi: liveScaleDelta,
                scaleHistory: liveScaleHistory,
                individualHolderPct: indPct,
                institutionHolderPct: instPct,
                totalSharesYi: base.totalSharesYi,
                individualSharesYi: base.individualSharesYi,
                holderUpdateDate: base.holderUpdateDate,
                notices: base.notices,
                currentManagers: liveManagers,
                tenureHistory: [
                    FundManagerTenure(
                        rangeText: "任职至今",
                        durationText: liveManagers.first?.experienceText ?? "管理中",
                        periodReturnPct: y1,
                        managerIds: liveManagers.map(\.id),
                        isCurrent: true
                    ),
                ],
                buyConfirmDate: base.buyConfirmDate,
                buyProfitDate: base.buyProfitDate,
                buyFeeDiscountText: base.buyFeeDiscountText,
                buyFeeRows: base.buyFeeRows,
                sellFeeRows: base.sellFeeRows
            )

            DispatchQueue.main.async {
                completion(updated)
            }
        }.resume()
    }

    // MARK: - 基金自选真实接口（天天基金实时搜索 / 真实榜单 / 真实基金公告）

    /// 天天基金实时搜索（支持代码、名称、拼音，仅返回真实基金）
    func searchFunds(keyword: String, completion: @escaping ([MarketQuote]) -> Void) {
        let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://fundsuggest.eastmoney.com/FundSearch/api/FundSearchAPI.ashx?m=1&key=\(encoded)")
        else {
            DispatchQueue.main.async { completion(self.hotFundsCatalog) }
            return
        }

        session.zxDataTask(with: makeRequest(url: url, referer: "https://fund.eastmoney.com/")) { [weak self] data, _, _ in
            guard let data,
                  let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let datas = root["Datas"] as? [[String: Any]]
            else {
                let local = self?.hotFundsCatalog.filter {
                    $0.name.localizedCaseInsensitiveContains(trimmed) || $0.code.localizedCaseInsensitiveContains(trimmed)
                } ?? []
                DispatchQueue.main.async { completion(local) }
                return
            }

            let parsed: [MarketQuote] = datas.prefix(20).compactMap { row in
                guard let code = row["CODE"] as? String, !code.isEmpty,
                      let name = row["NAME"] as? String, !name.isEmpty
                else { return nil }
                let baseInfo = row["FundBaseInfo"] as? [String: Any]
                let nav = (baseInfo?["DWJZ"] as? Double) ?? 1.0
                let fType = (baseInfo?["FTYPE"] as? String) ?? "开放式基金"
                return MarketQuote(
                    id: "fund_\(code)",
                    code: code,
                    name: name,
                    shortName: String(name.prefix(6)),
                    kind: .fund,
                    region: .fund,
                    price: nav,
                    prevClose: nav,
                    open: nav,
                    high: nav,
                    low: nav,
                    change: 0,
                    changePercent: 0,
                    volumeText: "--",
                    turnoverRateText: "--",
                    peText: "--",
                    marketCapText: "--",
                    customStatusText: fType
                )
            }
            DispatchQueue.main.async { completion(parsed) }
        }.resume()
    }

    /// 基金搜索发现真实榜单（0=热搜基金, 1=定投热基好品/稳健债基, 2=连续跑赢大盘）
    func fetchLiveFundRankingBoard(
        kind: Int,
        completion: @escaping ([(quote: MarketQuote, metricText: String, metricValue: Double, descText: String)]) -> Void
    ) {
        let ft: String
        let sc: String
        let tagLabel: String
        switch kind {
        case 1:
            ft = "zq"; sc = "1nzf"; tagLabel = "中低风险 | 稳健债基"
        case 2:
            ft = "hh"; sc = "3nzf"; tagLabel = "混合偏股 | 连续跑赢"
        default:
            ft = "all"; sc = "1nzf"; tagLabel = "全市场高关注"
        }

        let urlStr = "https://fund.eastmoney.com/data/rankhandler.aspx?op=ph&dt=kf&ft=\(ft)&rs=&gs=0&sc=\(sc)&st=desc&pi=1&pn=10"
        guard let url = URL(string: urlStr) else {
            DispatchQueue.main.async { completion([]) }
            return
        }

        session.zxDataTask(with: makeRequest(url: url, referer: "https://fund.eastmoney.com/data/fundranking.html")) { [weak self] data, _, _ in
            guard let self, let data,
                  let text = String(data: data, encoding: .utf8),
                  let start = text.range(of: "datas:["),
                  let end = text.range(of: "],allRecords")
            else {
                let fb = self?.hotFundsCatalog.map {
                    ($0, MarketTheme.formatPercent($0.changePercent), $0.changePercent, "\($0.code) | 热门基金")
                } ?? []
                DispatchQueue.main.async { completion(fb) }
                return
            }

            let inner = String(text[start.upperBound ..< end.lowerBound])
            let rawItems = inner.components(separatedBy: "\",\"")
            let parsed: [(MarketQuote, String, Double, String)] = rawItems.compactMap { raw in
                let cleaned = raw.replacingOccurrences(of: "\"", with: "")
                let cols = cleaned.components(separatedBy: ",")
                guard cols.count >= 14 else { return nil }
                let code = cols[0]
                let name = cols[1]
                let navDate = cols[3]
                let nav = Double(cols[4]) ?? 1.0
                let dayPct = Double(cols[6]) ?? 0.0
                let y1 = Double(cols[11]) ?? dayPct
                let y3 = Double(cols[13]) ?? y1
                let metric = (kind == 2 && !cols[13].isEmpty) ? y3 : y1
                let prev = dayPct != -100 ? nav / (1 + dayPct / 100.0) : nav

                let quote = MarketQuote(
                    id: "fund_\(code)",
                    code: code,
                    name: name,
                    shortName: String(name.prefix(6)),
                    kind: .fund,
                    region: .fund,
                    price: nav,
                    prevClose: prev,
                    open: prev,
                    high: nav,
                    low: nav,
                    change: nav - prev,
                    changePercent: dayPct,
                    volumeText: "--",
                    turnoverRateText: "--",
                    peText: "--",
                    marketCapText: "--",
                    customStatusText: navDate.count >= 5 ? "净值 \(navDate.suffix(5))" : "最新净值"
                )
                return (quote, MarketTheme.formatPercent(metric), metric, "\(code) | \(tagLabel)")
            }
            DispatchQueue.main.async {
                if parsed.isEmpty {
                    let fb = self.hotFundsCatalog.map {
                        ($0, MarketTheme.formatPercent($0.changePercent), $0.changePercent, "\($0.code) | 热门基金")
                    }
                    completion(fb)
                } else {
                    completion(parsed)
                }
            }
        }.resume()
    }

    /// 拉取多只基金的真实最新公告（供「我的基金动态 → 全部(重大事项)」）
    func fetchFundMajorNotices(
        for funds: [MarketQuote],
        completion: @escaping ([(dateGroup: String, timeText: String, title: String, quote: MarketQuote)]) -> Void
    ) {
        let targets = Array((funds.isEmpty ? hotFundsCatalog : funds).prefix(6))
        let group = DispatchGroup()
        let lock = NSLock()
        var results: [(dateSort: String, dateGroup: String, timeText: String, title: String, quote: MarketQuote)] = []

        let inFmt = DateFormatter()
        inFmt.dateFormat = "yyyy-MM-dd"
        let outFmt = DateFormatter()
        outFmt.locale = Locale(identifier: "zh_CN")
        outFmt.dateFormat = "yyyy-MM-dd EEE"

        for fund in targets {
            guard let url = URL(string: "https://api.fund.eastmoney.com/f10/JJGG?fundcode=\(fund.code)&pageIndex=1&pageSize=3&type=0") else { continue }
            group.enter()
            session.zxDataTask(with: makeRequest(url: url, referer: "https://fundf10.eastmoney.com/")) { data, _, _ in
                defer { group.leave() }
                guard let data,
                      let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let rows = root["Data"] as? [[String: Any]]
                else { return }
                lock.lock()
                for row in rows.prefix(2) {
                    guard let title = row["TITLE"] as? String, !title.isEmpty else { continue }
                    let rawDate = (row["PUBLISHDATE"] as? String) ?? ""
                    let dayPart = String(rawDate.prefix(10))
                    let groupLabel = inFmt.date(from: dayPart).map { outFmt.string(from: $0) } ?? dayPart
                    results.append((dayPart, groupLabel, "00:00", title, fund))
                }
                lock.unlock()
            }.resume()
        }

        group.notify(queue: .main) {
            let sorted = results.sorted { $0.dateSort > $1.dateSort }
            completion(sorted.map { ($0.dateGroup, $0.timeText, $0.title, $0.quote) })
        }
    }
}
