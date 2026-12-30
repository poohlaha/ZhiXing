//
//  MarketModels.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import UIKit

// MARK: - 颜色与深浅色主题

enum MarketTheme {
    /// 涨跌配色（支持红涨绿跌 / 绿涨红跌全局切换）
    static var upColor: UIColor {
        let greenUp = MarketStore.shared.isGreenUp
        return UIColor { trait in
            if greenUp {
                return trait.userInterfaceStyle == .dark
                    ? UIColor(red: 0.09, green: 0.72, blue: 0.50, alpha: 1)
                    : UIColor(red: 0.055, green: 0.608, blue: 0.431, alpha: 1)
            } else {
                return trait.userInterfaceStyle == .dark
                    ? UIColor(red: 1.0, green: 0.36, blue: 0.36, alpha: 1)
                    : UIColor(red: 0.90, green: 0.27, blue: 0.27, alpha: 1)
            }
        }
    }

    static var downColor: UIColor {
        let greenUp = MarketStore.shared.isGreenUp
        return UIColor { trait in
            if greenUp {
                return trait.userInterfaceStyle == .dark
                    ? UIColor(red: 1.0, green: 0.36, blue: 0.36, alpha: 1)
                    : UIColor(red: 0.90, green: 0.27, blue: 0.27, alpha: 1)
            } else {
                return trait.userInterfaceStyle == .dark
                    ? UIColor(red: 0.09, green: 0.72, blue: 0.50, alpha: 1)
                    : UIColor(red: 0.055, green: 0.608, blue: 0.431, alpha: 1)
            }
        }
    }

    static var upSoftBackground: UIColor {
        upColor.withAlphaComponent(0.12)
    }

    static var downSoftBackground: UIColor {
        downColor.withAlphaComponent(0.12)
    }

    static var pageBackground: UIColor {
        .systemGroupedBackground
    }

    /// 统一股票搜索框样式（圆角胶囊 + 主题色边框 + 小号 13pt 占位文案）
    static func styleStockSearchBar(_ searchBar: UISearchBar, placeholder: String) {
        searchBar.searchBarStyle = .minimal
        searchBar.tintColor = primaryColor
        let tf = searchBar.searchTextField
        tf.font = .systemFont(ofSize: 13.5, weight: .regular)
        tf.attributedPlaceholder = NSAttributedString(
            string: placeholder,
            attributes: [
                .font: UIFont.systemFont(ofSize: 13, weight: .regular),
                .foregroundColor: UIColor.tertiaryLabel,
            ]
        )
        tf.backgroundColor = AppGlassTheme.isEnabled ? AppGlassTheme.cardTintColor(level: .pill) : cardBackground
        tf.layer.cornerRadius = 18
        tf.layer.borderWidth = 1.2
        tf.layer.borderColor = (AppGlassTheme.isEnabled ? AppGlassTheme.cardBorderColor(level: .pill) : primaryColor).cgColor
        tf.clipsToBounds = true
    }

    static var cardBackground: UIColor {
        .secondarySystemGroupedBackground
    }

    static var softFill: UIColor {
        .tertiarySystemFill
    }

    static var primaryColor: UIColor {
        AppTheme.primaryColor
    }

    static var primarySoftBackground: UIColor {
        AppTheme.primaryColor.withAlphaComponent(0.14)
    }

    /// 停牌 / 平盘统一灰底胶囊色（图6）
    static var suspendedGrayColor: UIColor {
        UIColor { tc in
            tc.userInterfaceStyle == .dark
                ? UIColor(red: 0.36, green: 0.38, blue: 0.41, alpha: 1.0)
                : UIColor(red: 0.62, green: 0.63, blue: 0.64, alpha: 1.0)
        }
    }

    static func changeColor(for value: Double) -> UIColor {
        if value > 0.0001 { return upColor }
        if value < -0.0001 { return downColor }
        return .secondaryLabel
    }

    static func changeSoftBackground(for value: Double) -> UIColor {
        if value > 0.0001 { return upSoftBackground }
        if value < -0.0001 { return downSoftBackground }
        return softFill
    }

    static func formatPercent(_ value: Double) -> String {
        let sign = value > 0 ? "+" : ""
        return String(format: "%@%.2f%%", sign, value)
    }

    static func formatSigned(_ value: Double, decimals: Int = 2) -> String {
        let sign = value > 0 ? "+" : ""
        return String(format: "%@%.\(decimals)f", sign, value)
    }

    /// 除中国大陆外的地区标签（圆角主题色胶囊 + 与右侧代码留间距，适配深浅色模式）
    static func makeCodeRow(for quote: MarketQuote, codeLabel: UILabel) -> UIView {
        guard let tag = quote.marketRegionTag else { return codeLabel }
        let badge = UILabel()
        badge.text = " \(tag) "
        badge.font = .systemFont(ofSize: 9.5, weight: .bold)
        badge.textColor = .white
        badge.backgroundColor = primaryColor
        badge.layer.cornerRadius = 3
        badge.clipsToBounds = true
        badge.setContentHuggingPriority(.required, for: .horizontal)
        badge.setContentCompressionResistancePriority(.required, for: .horizontal)
        badge.heightAnchor.constraint(equalToConstant: 14).isActive = true

        let row = UIStackView(arrangedSubviews: [badge, codeLabel])
        row.axis = .horizontal
        row.spacing = 5
        row.alignment = .center
        row.isUserInteractionEnabled = false
        return row
    }
}

// MARK: - 核心标的类型与行情模型

enum MarketItemKind: String, Codable {
    case stock
    case fund
    case index
    case commodity
}

enum MarketRegion: String, Codable {
    case cnSH
    case cnSZ
    case hk
    case us
    case jp
    case kr
    case fund
    case commodity

    var badgeText: String {
        switch self {
        case .cnSH: return "沪"
        case .cnSZ: return "深"
        case .hk: return "港"
        case .us: return "美"
        case .jp: return "日"
        case .kr: return "韩"
        case .fund: return "基"
        case .commodity: return "全球"
        }
    }

    var badgeTint: UIColor {
        switch self {
        case .cnSH, .cnSZ: return MarketTheme.primaryColor
        case .hk: return .systemOrange
        case .us: return .systemBlue
        case .jp: return .systemIndigo
        case .kr: return .systemPink
        case .fund: return .systemTeal
        case .commodity: return .systemYellow
        }
    }

    /// 判断当前是否处于该市场的实时交易时段（用于自动轮询刷新，休市自动停止省电）
    func isTradingNow(now: Date = Date()) -> Bool {
        let cal = Calendar(identifier: .gregorian)
        switch self {
        case .cnSH, .cnSZ, .fund:
            let tz = TimeZone(identifier: "Asia/Shanghai") ?? .current
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            guard weekday >= 2, weekday <= 6 else { return false }
            let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            // 09:15–11:30（含集合竞价）或 13:00–14:59（15:00:00 准时收盘）
            return (mins >= 555 && mins <= 690) || (mins >= 780 && mins < 900)

        case .hk:
            let tz = TimeZone(identifier: "Asia/Hong_Kong") ?? .current
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            guard weekday >= 2, weekday <= 6 else { return false }
            let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            // 09:00–12:00 或 13:00–16:08（含收市竞价）
            return (mins >= 540 && mins <= 720) || (mins >= 780 && mins < 968)

        case .us:
            let tz = TimeZone(identifier: "America/New_York") ?? TimeZone(secondsFromGMT: -5 * 3600)!
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            guard weekday >= 2, weekday <= 6 else { return false }
            let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            // 美东 04:00–20:00（覆盖盘前、盘中与盘后）
            return mins >= 240 && mins <= 1200

        case .jp:
            let tz = TimeZone(identifier: "Asia/Tokyo") ?? .current
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            guard weekday >= 2, weekday <= 6 else { return false }
            let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            // 09:00–11:30 或 12:30–15:30 东京时间
            return (mins >= 540 && mins <= 690) || (mins >= 750 && mins < 930)

        case .kr:
            let tz = TimeZone(identifier: "Asia/Seoul") ?? .current
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            guard weekday >= 2, weekday <= 6 else { return false }
            let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            // 首尔 09:00–15:30
            return mins >= 540 && mins <= 930

        case .commodity:
            let tz = TimeZone(identifier: "Asia/Shanghai") ?? .current
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            return weekday >= 2 && weekday <= 6
        }
    }

    /// 判断当前是否处于盘前集合竞价时段（沪深京 09:15–09:30，港股 09:00–09:30）
    func isPreMarketCallAuction(now: Date = Date()) -> Bool {
        let cal = Calendar(identifier: .gregorian)
        switch self {
        case .cnSH, .cnSZ:
            let tz = TimeZone(identifier: "Asia/Shanghai") ?? .current
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            guard weekday >= 2, weekday <= 6 else { return false }
            let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            return mins >= 555 && mins < 570

        case .hk:
            let tz = TimeZone(identifier: "Asia/Hong_Kong") ?? .current
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            guard weekday >= 2, weekday <= 6 else { return false }
            let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            return mins >= 540 && mins < 570

        default:
            return false
        }
    }

    /// 判断当前是否处于工作日开盘前（含待开盘与盘前集合竞价，即尚未进入 09:30 连续竞价）
    func isBeforeContinuousOpen(now: Date = Date()) -> Bool {
        let cal = Calendar(identifier: .gregorian)
        switch self {
        case .cnSH, .cnSZ:
            let tz = TimeZone(identifier: "Asia/Shanghai") ?? .current
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            guard weekday >= 2, weekday <= 6 else { return false }
            let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            return mins < 570

        case .hk:
            let tz = TimeZone(identifier: "Asia/Hong_Kong") ?? .current
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            guard weekday >= 2, weekday <= 6 else { return false }
            let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            return mins < 570

        default:
            return false
        }
    }

    /// 判断当前日期是否为该市场固定法定休市日（如圣诞节、元旦、国庆等）
    func isMarketHoliday(now: Date = Date()) -> Bool {
        let cal = Calendar(identifier: .gregorian)
        let tzId: String = {
            switch self {
            case .cnSH, .cnSZ, .fund: return "Asia/Shanghai"
            case .hk: return "Asia/Hong_Kong"
            case .us: return "America/New_York"
            case .jp: return "Asia/Tokyo"
            case .kr: return "Asia/Seoul"
            case .commodity: return "America/New_York"
            }
        }()
        let tz = TimeZone(identifier: tzId) ?? .current
        let c = cal.dateComponents(in: tz, from: now)
        let m = c.month ?? 1
        let d = c.day ?? 1
        if m == 1 && d == 1 { return true } // 元旦全球休市
        switch self {
        case .kr:
            // 韩国：元旦、三一节(3/1)、儿童节(5/5)、显忠日(6/6)、光复节(8/15)、开天节(10/3)、韩文节(10/9)、圣诞节(12/25)、年底休市(12/31)
            return (m == 3 && d == 1) || (m == 5 && d == 5) || (m == 6 && d == 6)
                || (m == 8 && d == 15) || (m == 10 && (d == 3 || d == 9))
                || (m == 12 && (d == 25 || d == 31))
        case .hk:
            // 港股：劳动节(5/1)、回归纪念日(7/1)、国庆(10/1)、圣诞(12/25~26)
            return (m == 5 && d == 1) || (m == 7 && d == 1) || (m == 10 && d == 1)
                || (m == 12 && (d == 25 || d == 26))
        case .us, .commodity:
            // 美股/CME 期货：独立日(7/4 顺延补休)、圣诞节(12/25 顺延补休)、平安夜提前休市后(美东12/24 13:00后)
            let y = c.year ?? 2026
            let hmMin = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            if MarketRegion.isObservedFixedHoliday(month: 7, day: 4, year: y, currentMonth: m, currentDay: d, tz: tz) {
                return true
            }
            if MarketRegion.isObservedFixedHoliday(month: 12, day: 25, year: y, currentMonth: m, currentDay: d, tz: tz) {
                return true
            }
            if m == 1 && (d == 2 || d == 3) && MarketRegion.isObservedFixedHoliday(month: 1, day: 1, year: y, currentMonth: m, currentDay: d, tz: tz) {
                return true
            }
            if m == 12 && d == 24 && hmMin >= 13 * 60 {
                return true
            }
            if self == .commodity {
                var bjCal = Calendar(identifier: .gregorian)
                bjCal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
                let bc = bjCal.dateComponents([.month, .day], from: now)
                if (bc.month == 12 && bc.day == 25) || (bc.month == 1 && bc.day == 1) {
                    return true
                }
            }
            return false
        case .jp:
            // 日股：新年(1/1~1/3, 12/31)、建国纪念日(2/11)、天皇诞生日(2/23)、宪法纪念日(5/3~5/5)（注：圣诞节 12/25 日本正常开盘）
            return (m == 1 && d <= 3) || (m == 12 && d == 31)
                || (m == 2 && (d == 11 || d == 23)) || (m == 5 && d >= 3 && d <= 5)
        case .cnSH, .cnSZ, .fund:
            // A股：劳动节(5/1)、国庆(10/1~10/3)
            return (m == 5 && d == 1) || (m == 10 && d >= 1 && d <= 3)
        }
    }

    /// 固定日期节假日落周六/周日时顺延补休（周六 -> 周五，周日 -> 周一，用于美股等）
    static func isObservedFixedHoliday(month: Int, day: Int, year: Int, currentMonth: Int, currentDay: Int, tz: TimeZone) -> Bool {
        if currentMonth == month && currentDay == day { return true }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        guard let date = cal.date(from: DateComponents(year: year, month: month, day: day)) else { return false }
        let wd = cal.component(.weekday, from: date)
        let observedDate: Date?
        if wd == 7 {
            observedDate = cal.date(byAdding: .day, value: -1, to: date) // 周六 -> 周五
        } else if wd == 1 {
            observedDate = cal.date(byAdding: .day, value: 1, to: date) // 周日 -> 周一
        } else {
            observedDate = nil
        }
        guard let observedDate else { return false }
        let oc = cal.dateComponents([.month, .day], from: observedDate)
        return oc.month == currentMonth && oc.day == currentDay
    }

    /// 英国伦交所（LSE）法定圣诞/节礼日/元旦顺延补休（周六/周日顺延至下周一/周二）
    /// 例：2026-12-26 节礼日为周六 -> 2026-12-28 周一补休全天闭市
    static func isUKBankHoliday(now: Date = Date()) -> Bool {
        var cal = Calendar(identifier: .gregorian)
        let tz = TimeZone(identifier: "Europe/London") ?? .current
        cal.timeZone = tz
        let c = cal.dateComponents([.year, .month, .day], from: now)
        guard let y = c.year, let m = c.month, let d = c.day else { return false }

        // 元旦（落周六/周日顺延至下周一）
        if let ny = cal.date(from: DateComponents(year: y, month: 1, day: 1)) {
            let wd = cal.component(.weekday, from: ny)
            let observedDay = wd == 7 ? 3 : (wd == 1 ? 2 : 1)
            if m == 1 && (d == 1 || d == observedDay) { return true }
        }

        // 圣诞节(12/25) & 节礼日(12/26) 顺延规则
        if m == 12, let xmas = cal.date(from: DateComponents(year: y, month: 12, day: 25)) {
            let w25 = cal.component(.weekday, from: xmas) // 1=Sun, 6=Fri, 7=Sat
            switch w25 {
            case 7: // 12/25 周六, 12/26 周日 -> 12/27 周一 & 12/28 周二补休
                return d == 25 || d == 26 || d == 27 || d == 28
            case 1: // 12/25 周日, 12/26 周一 -> 12/26 & 12/27 周二补休
                return d == 25 || d == 26 || d == 27
            case 6: // 12/25 周五, 12/26 周六 -> 12/25 & 12/28 周一补休（如 2026 年）
                return d == 25 || d == 26 || d == 28
            default:
                return d == 25 || d == 26
            }
        }
        return false
    }

    /// 交易所半日市提前收盘本地分钟数（伦敦平安夜/跨年 12:30，美股平安夜 13:00）
    static func exchangeEarlyCloseMinutes(tzIdentifier: String, now: Date = Date()) -> Int? {
        var cal = Calendar(identifier: .gregorian)
        guard let tz = TimeZone(identifier: tzIdentifier) else { return nil }
        cal.timeZone = tz
        let c = cal.dateComponents([.month, .day, .weekday], from: now)
        let m = c.month ?? 1
        let d = c.day ?? 1
        let wd = c.weekday ?? 2
        guard wd >= 2, wd <= 6 else { return nil }
        if tzIdentifier == "Europe/London" && ((m == 12 && d == 24) || (m == 12 && d == 31)) {
            return 12 * 60 + 30
        }
        if tzIdentifier == "America/New_York" && (m == 12 && d == 24) {
            return 13 * 60
        }
        return nil
    }

    /// 当日是否仍处于盘中交易日时段（含午间休市，仅收盘后返回 false），用于控制分时图横轴按全天槽位比例绘制，避免午休时把上午半天拉满整条曲线
    func isIntradaySessionInProgress(now: Date = Date()) -> Bool {
        if isMarketHoliday(now: now) { return false }
        let cal = Calendar(identifier: .gregorian)
        switch self {
        case .cnSH, .cnSZ:
            let tz = TimeZone(identifier: "Asia/Shanghai") ?? .current
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            guard weekday >= 2 && weekday <= 6 else { return false }
            let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            return mins >= 570 && mins < 900 // 09:30 ~ 15:00（含 11:30~13:00 午间休市）
        case .hk:
            let tz = TimeZone(identifier: "Asia/Hong_Kong") ?? .current
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            guard weekday >= 2 && weekday <= 6 else { return false }
            let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            return mins >= 570 && mins < 960 // 09:30 ~ 16:00（含 12:00~13:00 午间休市）
        case .jp:
            let tz = TimeZone(identifier: "Asia/Tokyo") ?? .current
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            guard weekday >= 2 && weekday <= 6 else { return false }
            let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            return mins >= 540 && mins < 930 // 09:00 ~ 15:30（含 11:30~12:30 午间休市）
        case .kr:
            let tz = TimeZone(identifier: "Asia/Seoul") ?? .current
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            guard weekday >= 2 && weekday <= 6 else { return false }
            let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            return mins >= 540 && mins < 930 // 09:00 ~ 15:30
        default:
            return isTradingNow(now: now)
        }
    }

    /// 自动根据当前当地时间（含美东时区自动夏令时）生成交易/收盘状态文案
    func currentSessionStatusText(now: Date = Date()) -> String {
        switch self {
        case .cnSH, .cnSZ:
            let cal = Calendar(identifier: .gregorian)
            let tz = TimeZone(identifier: "Asia/Shanghai") ?? .current
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            let md = String(format: "%02d-%02d", comps.month ?? 1, comps.day ?? 1)
            if weekday == 1 || weekday == 7 || isMarketHoliday(now: now) { return "休市 \(md)" }
            if (mins >= 570 && mins <= 690) || (mins >= 780 && mins < 897) {
                return String(format: "交易中 %@ %02d:%02d", md, comps.hour ?? 9, comps.minute ?? 30)
            }
            if mins >= 897 && mins < 900 {
                return String(format: "收盘竞价中 %@ %02d:%02d", md, comps.hour ?? 14, comps.minute ?? 57)
            }
            if mins > 690 && mins < 780 { return "午间休市" }
            if mins >= 555 && mins < 570 {
                return "盘前集合竞价中 \(md)"
            }
            if mins < 555 { return "待开盘" }
            return "已收盘 \(md)"

        case .hk:
            let cal = Calendar(identifier: .gregorian)
            let tz = TimeZone(identifier: "Asia/Hong_Kong") ?? .current
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            let md = String(format: "%02d-%02d", comps.month ?? 1, comps.day ?? 1)
            if weekday == 1 || weekday == 7 || isMarketHoliday(now: now) { return "休市 \(md)" }
            if (mins >= 570 && mins <= 720) || (mins >= 780 && mins < 960) {
                return String(format: "交易中 %@ %02d:%02d", md, comps.hour ?? 9, comps.minute ?? 30)
            }
            if mins >= 960 && mins < 968 {
                return String(format: "收市竞价中 %@ %02d:%02d", md, comps.hour ?? 16, comps.minute ?? 0)
            }
            if mins > 720 && mins < 780 { return "午间休市" }
            if mins >= 540 && mins < 570 {
                return "盘前集合竞价中 \(md)"
            }
            if mins < 540 { return "待开盘" }
            return "已收盘 \(md)"

        case .us:
            let cal = Calendar(identifier: .gregorian)
            let tz = TimeZone(identifier: "America/New_York") ?? TimeZone(secondsFromGMT: -5 * 3600)!
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            let hm = String(format: "%02d:%02d", comps.hour ?? 0, comps.minute ?? 0)
            if isMarketHoliday(now: now) { return "休市 美东" }
            if weekday == 7 || (weekday == 1 && mins < 1200) { return "已收盘 美东16:00" }
            if mins >= 570 && mins <= 960 { return "盘中 \(hm) 美东" }
            if mins >= 240 && mins < 570 { return "盘前 \(hm) 美东" }
            if mins > 960 && mins <= 1200 { return "盘后 \(hm) 美东" }
            return "夜盘 \(hm) 美东"

        case .jp:
            let cal = Calendar(identifier: .gregorian)
            let tz = TimeZone(identifier: "Asia/Tokyo") ?? .current
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            if weekday == 1 || weekday == 7 || isMarketHoliday(now: now) { return "休市 东京" }
            if (mins >= 540 && mins <= 690) || (mins >= 750 && mins < 930) { return "交易中 东京" }
            if mins > 690 && mins < 750 { return "午间休市 东京" }
            if mins < 540 { return "待开盘 东京" }
            return "已收盘 东京15:30"

        case .kr:
            let cal = Calendar(identifier: .gregorian)
            let tz = TimeZone(identifier: "Asia/Seoul") ?? .current
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            if weekday == 1 || weekday == 7 || isMarketHoliday(now: now) { return "休市 首尔" }
            if mins >= 540 && mins <= 930 { return "交易中 首尔" }
            if mins < 540 { return "待开盘 首尔" }
            return "已收盘 首尔15:30"

        case .fund:
            return "净值估算 15:00"

        case .commodity:
            return "全球实时"
        }
    }
}

struct MarketQuote: Codable, Equatable, Identifiable {
    /// 腾讯接口代码或基金唯一标识，如 `sh000001` / `hk00700` / `usNVDA` / `fund_005827`
    let id: String
    let code: String
    let name: String
    let shortName: String
    let kind: MarketItemKind
    let region: MarketRegion
    var price: Double
    var prevClose: Double
    var open: Double
    var high: Double
    var low: Double
    var change: Double
    var changePercent: Double
    var volumeText: String
    var turnoverRateText: String
    var peText: String
    var marketCapText: String
    var customStatusText: String?
    var isSuspended: Bool?

    var isSuspendedNow: Bool {
        isSuspended == true
    }

    /// A 股场内 ETF / LOF（0.001 元最小变动单位，价格展示 3 位小数；排除 519xxx 场外基金）
    var isExchangeETF: Bool {
        guard region == .cnSH || region == .cnSZ else { return false }
        let c = code.filter(\.isNumber)
        if c.hasPrefix("519") { return false }
        return c.hasPrefix("51") || c.hasPrefix("56") || c.hasPrefix("58")
            || c.hasPrefix("159") || c.hasPrefix("16") || c.hasPrefix("50")
    }

    /// 海外大盘指数（英/欧/日/韩/澳等）与美股指数本地交易时区（自动处理冬令时/夏令时）
    var globalIndexSchedule: (tzIdentifier: String, tzLabel: String, startHM: String, endHM: String, slots: Int)? {
        let upper = code.uppercased()
            .replacingOccurrences(of: ".", with: "")
            .replacingOccurrences(of: "^", with: "")
        switch upper {
        case "FTSE", "UKX":
            return ("Europe/London", "伦敦时间", "08:00", "16:30", 510)
        case "GDAXI", "DAX":
            return ("Europe/Berlin", "法兰克福时间", "09:00", "17:30", 510)
        case "FCHI", "CAC":
            return ("Europe/Paris", "巴黎时间", "09:00", "17:30", 510)
        case "SX5E", "STOXX50E":
            return ("Europe/Berlin", "欧洲中部时间", "09:00", "17:30", 510)
        case "N225", "NI225", "TPX", "TOPIX":
            return ("Asia/Tokyo", "东京时间", "09:00", "15:30", 390)
        case "KS11", "KOSPI", "KOSDAQ", "KQ11":
            return ("Asia/Seoul", "首尔时间", "09:00", "15:30", 390)
        case "AS51", "AXJO":
            return ("Australia/Sydney", "悉尼时间", "10:00", "16:00", 360)
        case "SENSEX", "BSESN":
            return ("Asia/Kolkata", "孟买时间", "09:15", "15:30", 375)
        case "TWII", "TWSE":
            return ("Asia/Taipei", "台北时间", "09:00", "13:30", 270)
        case "STI":
            return ("Asia/Singapore", "新加坡时间", "09:00", "17:00", 480)
        case "VNINDEX":
            return ("Asia/Ho_Chi_Minh", "胡志明时间", "09:00", "14:45", 345)
        case "SSMI", "SMI":
            return ("Europe/Zurich", "苏黎世时间", "09:00", "17:30", 510)
        case "IBEX", "IBEX35":
            return ("Europe/Madrid", "马德里时间", "09:00", "17:30", 510)
        case "MIB", "FTSEMIB":
            return ("Europe/Rome", "米兰时间", "09:00", "17:30", 510)
        case "TSX", "GSPTSE":
            return ("America/Toronto", "多伦多时间", "09:30", "16:00", 390)
        case "MXX":
            return ("America/Mexico_City", "墨西哥城时间", "08:30", "15:00", 390)
        case "BVSP", "IBOV":
            return ("America/Sao_Paulo", "圣保罗时间", "10:00", "17:00", 420)
        case "DJI", "DJIA", "IXIC", "INX", "SPX", "NDX", "NDX100":
            return ("America/New_York", "美东时间", "09:30", "16:00", 390)
        default:
            let rawUpper = code.uppercased()
            if rawUpper.hasSuffix(".TW") || rawUpper.hasSuffix(".TWO") {
                return ("Asia/Taipei", "台北时间", "09:00", "13:30", 270)
            }
            return nil
        }
    }

    /// 海外大盘指数午间休市区间（本地时间分钟数，不含端点；如东京 11:30~12:30 跳过 11:31~12:29）
    var globalIndexLunchBreak: (startMin: Int, endMin: Int)? {
        let upper = code.uppercased()
            .replacingOccurrences(of: ".", with: "")
            .replacingOccurrences(of: "^", with: "")
        switch upper {
        case "N225", "NI225", "TPX", "TOPIX":
            return (11 * 60 + 30, 12 * 60 + 30)
        case "VNINDEX":
            return (11 * 60 + 30, 13 * 60)
        default:
            return nil
        }
    }

    /// 是否为美股大盘指数（图3：道琼斯/纳斯达克/标普500/纳斯达克100）
    var isUSMajorIndex: Bool {
        let upper = code.uppercased().replacingOccurrences(of: ".", with: "")
        return (region == .us && kind == .index)
            || ["DJI", "DJIA", "IXIC", "INX", "SPX", "NDX", "NDX100"].contains(upper)
    }

    /// 是否为中国大 A 指数（图8：上证指数/深证成指/创业板指/沪深300等）
    var isCNMajorIndex: Bool {
        (region == .cnSH || region == .cnSZ) && kind == .index
    }

    /// 是否为海外非美股大盘指数（图2/4/5：英国富时100/韩国KOSPI/日经225/德国DAX等，不含大A）
    var isOverseasMajorIndex: Bool {
        guard !isUSMajorIndex, !isUSFuture else { return false }
        if region == .cnSH || region == .cnSZ || region == .hk { return false }
        return globalIndexSchedule != nil || (kind == .index && (region == .jp || region == .kr || region == .commodity))
    }

    /// 除中国大陆（沪深京/基金）外，各海外地区代码标签（US / HK / JP / KR / TW / UK / DE / FR / EU / AU / IN / GL）
    var marketRegionTag: String? {
        if region == .cnSH || region == .cnSZ || region == .fund { return nil }
        let upper = code.uppercased()
        if upper.hasSuffix(".TW") || upper.hasSuffix(".TWO") || upper == "TWII" { return "TW" }
        if upper.hasSuffix(".KS") || upper.hasSuffix(".KQ") || upper == "KS11" || upper == "KOSPI" { return "KR" }
        if upper.hasSuffix(".T") || upper == "N225" || upper == "NI225" { return "JP" }
        if upper.hasSuffix(".L") || upper == "FTSE" || upper == "UKX" { return "UK" }
        if upper.hasSuffix(".DE") || upper == "GDAXI" || upper == "DAX" { return "DE" }
        if upper.hasSuffix(".PA") || upper == "FCHI" || upper == "CAC" { return "FR" }
        if upper == "SX5E" || upper == "STOXX50E" { return "EU" }
        if upper.hasSuffix(".AX") || upper == "AS51" || upper == "AXJO" { return "AU" }
        if upper == "SENSEX" || upper == "BSESN" { return "IN" }
        switch region {
        case .us: return "US"
        case .hk: return "HK"
        case .jp: return "JP"
        case .kr: return "KR"
        case .commodity: return "GL"
        case .cnSH, .cnSZ, .fund: return nil
        }
    }

    var statusText: String {
        customStatusText ?? region.currentSessionStatusText()
    }

    var priceDecimals: Int {
        if kind == .fund { return 4 }
        if kind == .index || isUSMajorIndex || isCNMajorIndex || isOverseasMajorIndex { return 2 }
        return 3
    }

    var formattedPrice: String {
        String(format: "%.\(priceDecimals)f", price)
    }
}

struct MarketHolding: Codable, Equatable {
    let itemId: String
    var shares: Double
    var costPrice: Double
    /// 买入待确认金额（元，0 表示无待确认）
    var pendingBuyAmount: Double
    /// 已实现累计盈亏（元，用于与持有收益合成累计收益）
    var realizedProfit: Double
    /// 是否定投标签
    var isAIP: Bool
    /// 特色标签（如支付宝「金选|指数基金」双色金标，nil 表示无）
    var featureBadge: String?
    /// 最近更新时间（用于「更新时间排序」）
    var updatedAt: Date

    init(
        itemId: String,
        shares: Double,
        costPrice: Double,
        pendingBuyAmount: Double = 0,
        realizedProfit: Double = 0,
        isAIP: Bool = false,
        featureBadge: String? = nil,
        updatedAt: Date = Date()
    ) {
        self.itemId = itemId
        self.shares = shares
        self.costPrice = costPrice
        self.pendingBuyAmount = pendingBuyAmount
        self.realizedProfit = realizedProfit
        self.isAIP = isAIP
        self.featureBadge = featureBadge
        self.updatedAt = updatedAt
    }

    private enum CodingKeys: String, CodingKey {
        case itemId, shares, costPrice, pendingBuyAmount, realizedProfit, isAIP, featureBadge, updatedAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        itemId = try c.decode(String.self, forKey: .itemId)
        shares = try c.decode(Double.self, forKey: .shares)
        costPrice = try c.decode(Double.self, forKey: .costPrice)
        pendingBuyAmount = try c.decodeIfPresent(Double.self, forKey: .pendingBuyAmount) ?? 0
        realizedProfit = try c.decodeIfPresent(Double.self, forKey: .realizedProfit) ?? 0
        isAIP = try c.decodeIfPresent(Bool.self, forKey: .isAIP) ?? false
        featureBadge = try c.decodeIfPresent(String.self, forKey: .featureBadge)
        updatedAt = try c.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date(timeIntervalSince1970: 0)
    }
}

/// 基金持仓账户总览快照（支持从支付宝顶部总资产截图 OCR 一键校准总金额、待确认金额、昨日/持有/累计收益）
struct FundHoldingsAccountSnapshot: Codable, Equatable {
    var totalAmount: Double
    var pendingBuyAmount: Double
    var yesterdayProfit: Double
    var holdProfit: Double
    var cumulativeProfit: Double
    /// 导入快照时刻对应的已识别明细汇总基线，用于在保留后续净值实时波动的同时，精准校准总资产与收益
    var baselineHoldingsAmount: Double
    var baselineYesterdayProfit: Double
    var baselineHoldProfit: Double
    var updatedAt: Date

    init(
        totalAmount: Double,
        pendingBuyAmount: Double,
        yesterdayProfit: Double,
        holdProfit: Double,
        cumulativeProfit: Double,
        baselineHoldingsAmount: Double = 0,
        baselineYesterdayProfit: Double = 0,
        baselineHoldProfit: Double = 0,
        updatedAt: Date = Date()
    ) {
        self.totalAmount = totalAmount
        self.pendingBuyAmount = pendingBuyAmount
        self.yesterdayProfit = yesterdayProfit
        self.holdProfit = holdProfit
        self.cumulativeProfit = cumulativeProfit
        self.baselineHoldingsAmount = baselineHoldingsAmount
        self.baselineYesterdayProfit = baselineYesterdayProfit
        self.baselineHoldProfit = baselineHoldProfit
        self.updatedAt = updatedAt
    }

    private enum CodingKeys: String, CodingKey {
        case totalAmount, pendingBuyAmount, yesterdayProfit, holdProfit, cumulativeProfit
        case baselineHoldingsAmount, baselineYesterdayProfit, baselineHoldProfit, updatedAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        totalAmount = try c.decode(Double.self, forKey: .totalAmount)
        pendingBuyAmount = try c.decode(Double.self, forKey: .pendingBuyAmount)
        yesterdayProfit = try c.decode(Double.self, forKey: .yesterdayProfit)
        holdProfit = try c.decode(Double.self, forKey: .holdProfit)
        cumulativeProfit = try c.decode(Double.self, forKey: .cumulativeProfit)
        baselineHoldingsAmount = try c.decodeIfPresent(Double.self, forKey: .baselineHoldingsAmount) ?? 0
        baselineYesterdayProfit = try c.decodeIfPresent(Double.self, forKey: .baselineYesterdayProfit) ?? 0
        baselineHoldProfit = try c.decodeIfPresent(Double.self, forKey: .baselineHoldProfit) ?? 0
        updatedAt = try c.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date()
    }

    /// 已实现历史盈亏差额（累计收益 - 持有收益）
    var realizedProfitOffset: Double {
        cumulativeProfit - holdProfit
    }
}

struct MarketSector: Codable, Equatable {
    let id: String
    let name: String
    let changePercent: Double
    let leadStockName: String
    let leadStockChange: Double
    let upCount: Int
    let downCount: Int
    let mainNetInflowYi: Double
    let category: MarketChannel
}

enum MarketSectorRankCategory: Int, CaseIterable {
    case all = 0
    case industry = 1
    case concept = 2
    case area = 3

    var title: String {
        switch self {
        case .all: return "全部"
        case .industry: return "行业"
        case .concept: return "概念"
        case .area: return "地域"
        }
    }

    var clsTypes: [String] {
        switch self {
        case .all: return ["industry", "concept", "area"]
        case .industry: return ["industry"]
        case .concept: return ["concept"]
        case .area: return ["area"]
        }
    }
}

struct MarketSectorRankItem: Equatable {
    let code: String
    let displayCode: String
    let name: String
    let changePercent: Double
    let mainNetInflowYi: Double
    let upCount: Int
    let downCount: Int
    let limitUpCount: Int
    let leadStockName: String
    let leadStockChangePercent: Double

    func toMarketSector() -> MarketSector {
        MarketSector(
            id: code,
            name: name,
            changePercent: changePercent,
            leadStockName: leadStockName.isEmpty ? name : leadStockName,
            leadStockChange: leadStockChangePercent,
            upCount: upCount,
            downCount: downCount,
            mainNetInflowYi: mainNetInflowYi,
            category: .stock
        )
    }
}

struct MarketMovementStock: Codable, Equatable {
    let id: String
    let name: String
    let changePercent: Double
}

struct MarketMovementEvent: Codable, Equatable {
    let id: String
    let timeText: String
    /// 相对 09:30 的交易分钟偏移（0 = 09:30, 120 = 11:30/13:00, 240 = 15:00）
    let minuteOffset: Int
    let sectorName: String
    let sectorChangePercent: Double
    let content: String
    let stocks: [MarketMovementStock]
}

enum MarketCNBoardFilter: Int, CaseIterable {
    case all = 0
    case mainBoard = 1
    case chiNext = 2
    case star = 3
    case bse = 4

    var title: String {
        switch self {
        case .all: return "全部"
        case .mainBoard: return "沪深主板"
        case .chiNext: return "创业板"
        case .star: return "科创板"
        case .bse: return "北交所"
        }
    }
}

struct MarketCNRankItem: Equatable {
    let quote: MarketQuote
    let isStarBoard: Bool
    let min5Pct: Double
    let turnoverRatio: Double
    let amountYi: Double
    let mainNetFlowWan: Double?
    let marketCapYi: Double
    let floatCapYi: Double
    let peRatio: Double
    let pbRatio: Double
    let amplitudePct: Double
    let day5Pct: Double?
    let day20Pct: Double?
    let day60Pct: Double?
    let day120Pct: Double?
    let day250Pct: Double?
    let ytdPct: Double?
}

enum MarketETFCategory: Int, CaseIterable {
    case all = 0
    case cn = 1
    case crossBorder = 2
    case bond = 3
    case commodity = 4
    case money = 5

    var title: String {
        switch self {
        case .all: return "全部"
        case .cn: return "沪深"
        case .crossBorder: return "跨境"
        case .bond: return "债券"
        case .commodity: return "商品"
        case .money: return "货币"
        }
    }

    static func classify(code: String, name: String) -> MarketETFCategory {
        let digits = code.components(separatedBy: ".").first ?? code
        let n = name
        if n.contains("货币") || n.contains("添益") || n.contains("日利") || n.contains("快线") || n.contains("现金") || n.contains("理财")
            || (digits >= "511600" && digits <= "511999")
        {
            return .money
        }
        if n.contains("债") || n.contains("存单") || n.contains("城投") || n.contains("国开") || n.contains("政金") || n.contains("利率") || n.contains("信用")
            || (digits >= "511010" && digits <= "511599")
            || digits == "159649" || digits == "159650" || digits == "159651" || digits == "159816"
        {
            return .bond
        }
        if n.contains("黄金") || n.contains("金ETF") || n.contains("白银") || n.contains("豆粕") || n.contains("有色期货") || n.contains("能源化工") || n.contains("原油") || n.contains("商品")
            || (digits >= "518800" && digits <= "518899")
            || digits == "159934" || digits == "159937" || digits == "159980" || digits == "159981" || digits == "159985"
        {
            return .commodity
        }
        if n.contains("港") || n.contains("恒生") || n.contains("H股") || n.contains("纳指") || n.contains("纳斯达克")
            || n.contains("标普") || n.contains("日经") || n.contains("德国") || n.contains("法国") || n.contains("沙特")
            || n.contains("东南亚") || n.contains("亚太") || n.contains("美国") || n.contains("道琼斯") || n.contains("中概")
            || n.contains("跨境") || n.contains("QDII") || n.contains("香港") || n.contains("东证") || n.contains("泛欧")
            || (digits >= "513000" && digits <= "513999")
            || (digits >= "520000" && digits <= "520999")
        {
            return .crossBorder
        }
        return .cn
    }
}

struct MarketETFRankItem: Equatable {
    let quote: MarketQuote
    let category: MarketETFCategory
    let min5Pct: Double
    let premiumRate: Double
    let amountYi: Double
    let fundScaleYi: Double
    let day5Pct: Double
    let day20Pct: Double
    let day60Pct: Double
    let day120Pct: Double?
    let day250Pct: Double?
    let ytdPct: Double
    let indexGroupKey: String

    /// 提取跟踪指数名称分组键（如「半导体设备ETF易方达」「半导体设备ETF国泰」均归入「半导体设备」）
    static func makeIndexGroupKey(from name: String) -> String {
        let upper = name.uppercased()
        if let range = upper.range(of: "ETF") {
            let prefix = String(name[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
            if !prefix.isEmpty {
                return prefix
            }
        }
        return name.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

struct MarketUSRankItem: Equatable {
    let quote: MarketQuote
    /// 成交额（亿美元）
    let amountYi: Double
    /// 总市值（亿美元，nil 表示 ETF 无市值展示「--」）
    let marketCapYi: Double?
    /// 持有该股票占比最高的关联 ETF（"-" 表示无）
    let relatedETF: String
}

/// 美股首页指数条自定义股票持久化存储（核心指数不可删但可参与排序，自定义美股支持添加、删除、拖拽排序）
final class MarketUSCustomStore {
    static let shared = MarketUSCustomStore()
    static let didChangeNotification = Notification.Name("MarketUSCustomStocksDidChange")

    private let storageKey = "zhixing_us_custom_stocks_v1"
    private let orderKey = "zhixing_us_index_order_v1"

    private init() {}

    func loadCustomQuotes() -> [MarketQuote] {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              var decoded = try? JSONDecoder().decode([MarketQuote].self, from: data)
        else { return [] }
        for i in decoded.indices where decoded[i].id == "em_100_FTSEMIB" {
            decoded[i] = MarketQuote(
                id: "em_100_MIB",
                code: "MIB",
                name: decoded[i].name,
                shortName: decoded[i].shortName,
                kind: decoded[i].kind,
                region: decoded[i].region,
                price: decoded[i].price,
                prevClose: decoded[i].prevClose,
                open: decoded[i].open,
                high: decoded[i].high,
                low: decoded[i].low,
                change: decoded[i].change,
                changePercent: decoded[i].changePercent,
                volumeText: decoded[i].volumeText,
                turnoverRateText: decoded[i].turnoverRateText,
                peText: decoded[i].peText,
                marketCapText: decoded[i].marketCapText
            )
        }
        return decoded
    }

    func saveCustomQuotes(_ quotes: [MarketQuote]) {
        if let data = try? JSONEncoder().encode(quotes) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
        NotificationCenter.default.post(name: Self.didChangeNotification, object: nil)
    }

    func loadOrderIDs() -> [String] {
        UserDefaults.standard.stringArray(forKey: orderKey) ?? []
    }

    func saveOrderIDs(_ ids: [String], notify: Bool = true) {
        UserDefaults.standard.set(ids, forKey: orderKey)
        if notify {
            NotificationCenter.default.post(name: Self.didChangeNotification, object: nil)
        }
    }

    func saveCustomQuotes(_ quotes: [MarketQuote], orderIDs: [String]) {
        if let data = try? JSONEncoder().encode(quotes) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
        UserDefaults.standard.set(orderIDs, forKey: orderKey)
        NotificationCenter.default.post(name: Self.didChangeNotification, object: nil)
    }

    func add(_ quote: MarketQuote) {
        var list = loadCustomQuotes()
        guard !list.contains(where: { $0.id == quote.id }) else { return }
        list.append(quote)
        saveCustomQuotes(list)
    }

    func remove(id: String) {
        var list = loadCustomQuotes()
        list.removeAll { $0.id == id }
        saveCustomQuotes(list)
    }
}

/// 全球市场指数条自定义指数/标的持久化存储（核心指数不可删但可参与排序，自定义支持添加、删除、拖拽排序）
final class MarketGlobalCustomStore {
    static let shared = MarketGlobalCustomStore()
    static let didChangeNotification = Notification.Name("MarketGlobalCustomIndicesDidChange")

    private let storageKey = "zhixing_global_custom_indices_v1"
    private let orderKey = "zhixing_global_index_order_v1"

    private init() {}

    func loadCustomQuotes() -> [MarketQuote] {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              var decoded = try? JSONDecoder().decode([MarketQuote].self, from: data)
        else { return [] }
        for i in decoded.indices where decoded[i].id == "em_100_FTSEMIB" {
            decoded[i] = MarketQuote(
                id: "em_100_MIB",
                code: "MIB",
                name: decoded[i].name,
                shortName: decoded[i].shortName,
                kind: decoded[i].kind,
                region: decoded[i].region,
                price: decoded[i].price,
                prevClose: decoded[i].prevClose,
                open: decoded[i].open,
                high: decoded[i].high,
                low: decoded[i].low,
                change: decoded[i].change,
                changePercent: decoded[i].changePercent,
                volumeText: decoded[i].volumeText,
                turnoverRateText: decoded[i].turnoverRateText,
                peText: decoded[i].peText,
                marketCapText: decoded[i].marketCapText
            )
        }
        return decoded
    }

    func saveCustomQuotes(_ quotes: [MarketQuote]) {
        if let data = try? JSONEncoder().encode(quotes) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
        NotificationCenter.default.post(name: Self.didChangeNotification, object: nil)
    }

    func loadOrderIDs() -> [String] {
        UserDefaults.standard.stringArray(forKey: orderKey) ?? []
    }

    func saveOrderIDs(_ ids: [String], notify: Bool = true) {
        UserDefaults.standard.set(ids, forKey: orderKey)
        if notify {
            NotificationCenter.default.post(name: Self.didChangeNotification, object: nil)
        }
    }

    func saveCustomQuotes(_ quotes: [MarketQuote], orderIDs: [String]) {
        if let data = try? JSONEncoder().encode(quotes) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
        UserDefaults.standard.set(orderIDs, forKey: orderKey)
        NotificationCenter.default.post(name: Self.didChangeNotification, object: nil)
    }

    func add(_ quote: MarketQuote) {
        var list = loadCustomQuotes()
        guard !list.contains(where: { $0.id == quote.id }) else { return }
        list.append(quote)
        saveCustomQuotes(list)
    }

    func remove(id: String) {
        var list = loadCustomQuotes()
        list.removeAll { $0.id == id }
        saveCustomQuotes(list)
    }
}

enum MarketChannel: Int, CaseIterable, Codable {
    case stock = 0
    case fund = 1
    case commodity = 2

    var title: String {
        switch self {
        case .stock: return "股票"
        case .fund: return "基金"
        case .commodity: return "黄金·期货·外汇"
        }
    }
}

struct MarketOverviewSnapshot: Codable {
    let mainNetInflowYi: Double
    let yesterdayMainNetInflowYi: Double?
    let sentimentScore: Int
    let sentimentLabel: String
    let yesterdayLimitUpPct: Double
    let limitUpCount: Int
    let limitDownCount: Int
    /// 真实 11 档分布（财联社）或 9 档兜底
    let histogramCounts: [Int]
    let upTotal: Int
    let flatTotal: Int
    let downTotal: Int
    let totalVolumeYi: Double
    let volumeDeltaYi: Double
    /// 财联社预测今日三市总成交额（亿元）
    let predictedVolumeYi: Double?

    init(
        mainNetInflowYi: Double,
        yesterdayMainNetInflowYi: Double? = nil,
        sentimentScore: Int,
        sentimentLabel: String,
        yesterdayLimitUpPct: Double,
        limitUpCount: Int,
        limitDownCount: Int,
        histogramCounts: [Int],
        upTotal: Int,
        flatTotal: Int,
        downTotal: Int,
        totalVolumeYi: Double,
        volumeDeltaYi: Double,
        predictedVolumeYi: Double? = nil
    ) {
        self.mainNetInflowYi = mainNetInflowYi
        self.yesterdayMainNetInflowYi = yesterdayMainNetInflowYi
        self.sentimentScore = sentimentScore
        self.sentimentLabel = sentimentLabel
        self.yesterdayLimitUpPct = yesterdayLimitUpPct
        self.limitUpCount = limitUpCount
        self.limitDownCount = limitDownCount
        self.histogramCounts = histogramCounts
        self.upTotal = upTotal
        self.flatTotal = flatTotal
        self.downTotal = downTotal
        self.totalVolumeYi = totalVolumeYi
        self.volumeDeltaYi = volumeDeltaYi
        self.predictedVolumeYi = predictedVolumeYi
    }
}

struct MarketSentimentDetail {
    let tabTitle: String
    let score: Int
    let tag: String
    let rotationSpeed: Int
    let positionAdvice: String
    let interpretation: String
}

struct MarketCapitalDayBar {
    let date: String
    let netYi: Double
    let indexChangePct: Double
}

struct MarketHeatTile {
    let name: String
    let netYi: Double
    let changePct: Double
}

struct MarketCandle {
    let date: String
    let open: Double
    let close: Double
    let high: Double
    let low: Double
    let volume: Double
}

// MARK: - 基金深度详情模型

struct FundPerfPoint {
    let date: String
    let fundReturn: Double
    let peerReturn: Double
    let benchmarkReturn: Double
}

struct FundPerfRow {
    let period: String
    let changePct: Double?
    let indexText: String
    let rankText: String
    var peerAvgText: String = "--"
}

struct FundNavRow {
    let date: String
    let unitNav: Double
    let accNav: Double
    let dayChangePct: Double
}

struct FundAipRow {
    let period: String
    let normalReturnPct: Double
}

struct FundDividendRow {
    let regDate: String
    let payDate: String
    let planText: String
    let estimate10wText: String
    let announceDate: String
}

struct FundAssetSlice {
    let name: String
    let percent: Double
    let color: UIColor
}

struct FundIndustryItem {
    let name: String
    let percent: Double
    let color: UIColor
}

struct FundHoldingStock {
    let quote: MarketQuote
    let weightPct: Double
    let quarterDeltaText: String
    var industryTag: String = ""
}

struct FundHoldingBond {
    let name: String
    let tags: [String]
    let weightPct: Double
    let quarterDeltaText: String
}

struct FundHoldingFund {
    let code: String
    let name: String
    let isETF: Bool
    let weightPct: Double
    let quarterDeltaText: String
}

struct FundQuarterHoldings {
    let quarterDate: String
    let assets: [FundAssetSlice]
    let industries: [FundIndustryItem]
    let stocks: [FundHoldingStock]
    let bonds: [FundHoldingBond]
    var funds: [FundHoldingFund] = []
}

struct FundScalePoint {
    let quarterDate: String
    let scaleYi: Double
}

struct FundNoticeItem {
    enum Category: String, CaseIterable {
        case all = "全部"
        case operation = "发行运作"
        case report = "定期报告"
        case other = "其他公告"
    }

    let date: String
    let category: Category
    let title: String
    var noticeId: String = ""
}

struct FundManagerManagedFund {
    let quote: MarketQuote
    let tags: [String]
    let threeYearPct: Double
    let tenureReturnPct: Double
    var hasThreeYearReturn: Bool = true
    var perfLabel: String = "近三年涨跌幅"
    var isPurchasable: Bool = true
}

struct FundManagerAward {
    let fundTitle: String
    let awardName: String
    let awardDetail: String
}

struct FundManagerMetrics {
    /// 赚钱能力超越同类百分比 (0~100，来自东财 SY1 * 10)
    let profitBeatPct: Double
    /// 抗跌能力超越同类百分比 (0~100，来自东财 SRT1 * 10)
    let drawdownBeatPct: Double
    /// 投资性价比超越同类百分比 (0~100，来自东财 SSP1 * 10)
    let sharpeBeatPct: Double
    /// 任职年化/滚动收益率 (%)
    let annualReturnPct: Double
    /// 最大回撤 (%)
    let maxDrawdownPct: Double
    /// 收益回撤比
    let returnDrawdownRatio: Double
    /// 东财官方代表基金代码（PRECODE，用于精准计算经理指标 1Y/3Y/5Y 滚动收益率与最大回撤）
    var representativeFundCode: String? = nil
}

struct FundManagerProfile {
    let id: String
    let name: String
    let avatarText: String
    let avatarColorHex: String
    let avatarURL: String?
    let shortBio: String
    let fullBio: String
    let focusType: String
    let experienceText: String
    let experienceShort: String
    let avgAnnualReturnText: String
    let avgAnnualReturnValue: Double?
    let currentFundTenureText: String
    let currentFundTenureRange: String
    let currentFundReturnPct: Double
    let totalScaleText: String
    let investmentDist: [(String, String, Bool)]
    let managedFunds: [FundManagerManagedFund]
    var awards: [FundManagerAward] = []
    var metrics: FundManagerMetrics? = nil
}

struct FundManagerTenure {
    let rangeText: String
    let durationText: String
    let periodReturnPct: Double
    let managerIds: [String]
    let isCurrent: Bool
    var managerNames: [String] = []
}

struct FundRuleFeeRow {
    let condition: String
    let originalText: String?
    let discountedText: String
}

struct FundDetailBundle {
    let quote: MarketQuote
    let fundTypeText: String
    let riskLevelText: String
    let oneYearPct: Double
    let threeYearPct: Double
    let navDateText: String
    /// 单日限额（nil 表示不限额）
    let dailyQuotaYuan: Int?
    let maxDrawdownPct: Double
    let drawdownRecoveryText: String
    let perfSeries: [FundPerfPoint]
    let perfRows: [FundPerfRow]
    let navRows: [FundNavRow]
    let aipRows: [FundAipRow]
    let recentOneYearDividendSummary: String
    let dividendRows: [FundDividendRow]
    let quarters: [FundQuarterHoldings]
    let establishedDate: String
    let establishedAgeText: String
    let fullName: String
    let managerCompany: String
    let custodianBank: String
    let investmentPhilosophy: String
    var investmentStrategy: String = ""
    var benchmarkText: String = ""
    var mgmtFeeText: String = "--"
    var custodyFeeText: String = "--"
    var salesFeeText: String = "--"
    let scaleYi: Double
    let scaleDeltaYi: Double
    let scaleHistory: [FundScalePoint]
    let individualHolderPct: Double
    let institutionHolderPct: Double
    let totalSharesYi: Double
    let individualSharesYi: Double
    let holderUpdateDate: String
    let notices: [FundNoticeItem]
    var currentManagers: [FundManagerProfile]
    let tenureHistory: [FundManagerTenure]
    let buyConfirmDate: String
    let buyProfitDate: String
    let buyFeeDiscountText: String
    let buyFeeRows: [FundRuleFeeRow]
    let sellFeeRows: [FundRuleFeeRow]
    /// 成立来涨跌幅 / 今年来涨跌幅 / 成立是否满1年 / 跟踪指数与关联板块
    var sinceInceptionPct: Double = 0
    var yearToDatePct: Double = 0
    var isNewFundWithinOneYear: Bool = false
    var hasThreeYearReturn: Bool = true
    var trackingIndexName: String? = nil
    var trackingIndexSymbol: String? = nil
    var relatedSectorName: String? = nil
    var relatedSectorQuote: MarketQuote? = nil
    /// 真实全周期历史净值与基准/跟踪指数/同类平均日频序列（用于精准按周期切片）
    var fullNavHistory: [(date: String, nav: Double)] = []
    var trackingIndexHistory: [String: Double] = [:]
    var peerAvgHistory: [String: Double] = [:]
    var benchmarkHistory: [String: Double] = [:]
    var currentManagerFundTenureText: String? = nil
    var currentManagerFundStartDate: String? = nil
    /// 近4季度规模变化（最新季度 vs 4个季度前，单位：亿）
    var fourQuarterScaleDeltaYi: Double? = nil
    /// 基金产品资料概要 PDF 地址（东方财富公告 H2 PDF）
    var productSummaryPdfURL: String? = nil
    /// 是否暂停申购（SGZT 包含 "暂停申购"）
    var isPurchaseSuspended: Bool = false
    /// 是否 QDII 基金（影响截止时间与 T+N 确认日）
    var isQDII: Bool = false
    /// 买入截止文案（如 "今日15点前" / "今日14点前"）
    var buyCutoffText: String = "今日15点前"
    /// 卖出确认份额日（带星期，如 "12-25(星期五)"）
    var sellConfirmDateWeekday: String = ""
    /// 卖出到银行卡预计到账日（带星期，如 "12-28(星期一)"）
    var sellBankArriveDateWeekday: String = ""
    /// 基金公司 ID、管理规模、成立日期与简介
    var companyId: String = ""
    var companyScaleText: String = "--"
    var companyEstablishDate: String = "--"
    var companyIntroText: String = ""
}

/// 美股 23 小时分时时段（对齐图4：自动切换 / 盘前 / 盘中 / 盘后 / 夜盘 / 全部分时）
enum USMarketSession: String, CaseIterable {
    case auto = "自动切换"
    case preMarket = "盘前分时"
    case regular = "盘中分时"
    case postMarket = "盘后分时"
    case overnight = "夜盘分时"
    case all = "全部分时"

    var shortTabTitle: String {
        switch self {
        case .auto: return Self.currentLiveSession().shortTabTitle
        case .preMarket: return "盘前"
        case .regular: return "盘中"
        case .postMarket: return "盘后"
        case .overnight: return "夜盘"
        case .all: return "全部"
        }
    }

    var axisLabels: [String] {
        switch self {
        case .auto: return Self.currentLiveSession().axisLabels
        case .preMarket: return ["04:00", "美东时间", "09:30"]
        case .regular: return ["09:30", "美东时间", "16:00"]
        case .postMarket: return ["16:00", "美东时间", "20:00"]
        case .overnight: return ["20:00", "美东时间", "04:00"]
        case .all: return ["20:00", "04:00", "美东时间", "20:00"]
        }
    }

    var totalSlots: Int {
        switch self {
        case .auto: return Self.currentLiveSession().totalSlots
        case .preMarket: return 330
        case .regular: return 390
        case .postMarket: return 240
        case .overnight: return 480
        case .all: return 1440
        }
    }

    static func isWeekend(now: Date = Date()) -> Bool {
        let cal = Calendar(identifier: .gregorian)
        let tz = TimeZone(identifier: "America/New_York") ?? TimeZone(secondsFromGMT: -5 * 3600)!
        let comps = cal.dateComponents(in: tz, from: now)
        let weekday = comps.weekday ?? 2
        let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
        // 周五 20:00 后、周六全天、周日 20:00 前为休市周末
        if weekday == 7 { return true }
        if weekday == 6, mins >= 1200 { return true }
        if weekday == 1, mins < 1200 { return true }
        return false
    }

    static func currentETMinutes(now: Date = Date()) -> Int {
        let cal = Calendar(identifier: .gregorian)
        let tz = TimeZone(identifier: "America/New_York") ?? TimeZone(secondsFromGMT: -5 * 3600)!
        let comps = cal.dateComponents(in: tz, from: now)
        return (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
    }

    static func currentLiveSession(now: Date = Date()) -> USMarketSession {
        if isWeekend(now: now) || MarketRegion.us.isMarketHoliday(now: now) { return .all }
        let mins = currentETMinutes(now: now)
        if mins >= 240, mins < 570 { return .preMarket }
        if mins >= 570, mins <= 960 { return .regular }
        if mins > 960, mins < 1200 { return .postMarket }
        return .overnight
    }
}

extension MarketQuote {
    /// 判断该标的是否处于法定休市日（统一处理英国/欧美圣诞与节礼日周末顺延补休，避免将英国富时100等误当普通外盘或工作日）
    func isHolidayNow(now: Date = Date()) -> Bool {
        if let sched = globalIndexSchedule {
            if sched.tzIdentifier == "Europe/London" {
                return MarketRegion.isUKBankHoliday(now: now)
            }
            var localCal = Calendar(identifier: .gregorian)
            localCal.timeZone = TimeZone(identifier: sched.tzIdentifier) ?? .current
            let lc = localCal.dateComponents([.month, .day], from: now)
            let lm = lc.month ?? 1
            let ld = lc.day ?? 1
            if lm == 1 && ld == 1 { return true }
            if sched.tzIdentifier == "Europe/Berlin" || sched.tzIdentifier == "Europe/Paris" {
                return lm == 12 && (ld == 24 || ld == 25 || ld == 26 || ld == 31)
            }
            if sched.tzIdentifier == "Asia/Tokyo" {
                return MarketRegion.jp.isMarketHoliday(now: now)
            }
            if sched.tzIdentifier == "Asia/Seoul" {
                return MarketRegion.kr.isMarketHoliday(now: now)
            }
            if sched.tzIdentifier == "America/New_York" {
                return MarketRegion.us.isMarketHoliday(now: now)
            }
        }
        return region.isMarketHoliday(now: now)
    }

    /// 是否为美股指期货（23 小时连续交易，支持夜盘/全时段分时）
    var isUSFuture: Bool {
        let upper = code.uppercased()
        if ["NQ00Y", "YM00Y", "ES00Y", "NQ", "YM", "ES", "NQMAIN", "YMMAIN", "ESMAIN",
            "NQ1!", "YM1!", "ES1!", "NQ!", "YM!", "ES!", "NQ=F", "YM=F", "ES=F"].contains(upper)
        {
            return true
        }
        return name.contains("当月连续") || name.contains("主连")
    }

    /// 是否支持美股 23 小时分时下拉（美股个股/ETF 及美股指期货统一支持）
    var supportsUSExtendedSessions: Bool {
        (region == .us && kind != .index) || isUSFuture
    }
}

/// 美股盘前 / 盘后 / 夜盘实时扩展报价（自选行下方与详情顶部展示）
struct USExtendedQuote: Equatable {
    let sessionTag: String // "盘前" / "盘后" / "夜盘"
    let price: Double
    let change: Double
    let changePercent: Double
    let timeText: String // 美东时间 e.g. "20:00"
}
