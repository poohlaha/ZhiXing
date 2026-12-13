//
//  ChineseCalendarHelper.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import Foundation

/// 单日日历农历/节气/节日信息
struct ChineseDayInfo {
    enum Kind {
        case festival   // 公历或农历节日（如 元旦、春节、中秋、圣诞）
        case solarTerm  // 二十四节气（如 小雪、大雪、冬至、清明）
        case lunarMonth // 农历初一（显示月份名，如 正月、冬月、腊月）
        case lunarDay   // 普通农历日期（如 初二、十五、廿三）
    }

    let text: String
    let kind: Kind

    var isHighlighted: Bool {
        kind == .festival || kind == .solarTerm
    }
}

/// 农历、二十四节气与常见节日计算工具（纯本地，无需联网）
enum ChineseCalendarHelper {
    private static let chineseCalendar = Calendar(identifier: .chinese)
    private static let gregorianCalendar = Calendar(identifier: .gregorian)

    private static let lunarMonths = [
        "正月", "二月", "三月", "四月", "五月", "六月",
        "七月", "八月", "九月", "十月", "冬月", "腊月",
    ]

    private static let lunarDays = [
        "初一", "初二", "初三", "初四", "初五", "初六", "初七", "初八", "初九", "初十",
        "十一", "十二", "十三", "十四", "十五", "十六", "十七", "十八", "十九", "二十",
        "廿一", "廿二", "廿三", "廿四", "廿五", "廿六", "廿七", "廿八", "廿九", "三十",
    ]

    /// 公历常见节日（月*100 + 日）
    private static let solarFestivals: [Int: String] = [
        101: "元旦",
        214: "情人节",
        308: "妇女节",
        401: "愚人节",
        501: "劳动节",
        504: "青年节",
        601: "儿童节",
        701: "建党节",
        801: "建军节",
        910: "教师节",
        1001: "国庆",
        1224: "平安夜",
        1225: "圣诞",
    ]

    /// 农历常见传统节日（月*100 + 日）
    private static let lunarFestivals: [Int: String] = [
        101: "春节",
        115: "元宵",
        202: "龙抬头",
        505: "端午",
        707: "七夕",
        715: "中元",
        815: "中秋",
        909: "重阳",
        1208: "腊八",
        1223: "小年",
    ]

    /// 21 世纪（2000-2099）二十四节气 C 常数表（按 1 月小寒起排）
    private static let solarTermNames = [
        "小寒", "大寒", "立春", "雨水", "惊蛰", "春分",
        "清明", "谷雨", "立夏", "小满", "芒种", "夏至",
        "小暑", "大暑", "立秋", "处暑", "白露", "秋分",
        "寒露", "霜降", "立冬", "小雪", "大雪", "冬至",
    ]

    private static let solarTermC21: [Double] = [
        5.4055, 20.12, 3.87, 18.73, 5.63, 20.646,
        4.81, 20.1, 5.52, 21.04, 5.678, 21.37,
        7.108, 22.83, 7.5, 23.13, 7.646, 23.042,
        8.318, 23.438, 7.438, 22.36, 7.18, 21.94,
    ]

    /// 判断是否为中国常见法定节假日（元旦、除夕/春节初一至初三、清明、劳动节、端午、中秋、国庆1-3日）
    static func isLegalHoliday(_ date: Date) -> Bool {
        let gComps = gregorianCalendar.dateComponents([.year, .month, .day], from: date)
        let gYear = gComps.year ?? 2026
        let gMonth = gComps.month ?? 1
        let gDay = gComps.day ?? 1

        // 公历法定节日：元旦(1/1)、劳动节(5/1)、国庆(10/1-10/3)
        if (gMonth == 1 && gDay == 1)
            || (gMonth == 5 && gDay == 1)
            || (gMonth == 10 && (1 ... 3).contains(gDay))
        {
            return true
        }

        // 清明节气
        if solarTerm(year: gYear, month: gMonth, day: gDay) == "清明" {
            return true
        }

        // 除夕（明天为正月初一）
        if let tomorrow = gregorianCalendar.date(byAdding: .day, value: 1, to: date) {
            let tomorrowLunar = chineseCalendar.dateComponents([.month, .day], from: tomorrow)
            if tomorrowLunar.month == 1, tomorrowLunar.day == 1, tomorrowLunar.isLeapMonth != true {
                return true
            }
        }

        // 农历法定节日（非闰月）：春节(正月初一~初三)、端午(五月初五)、中秋(八月十五)
        let lComps = chineseCalendar.dateComponents([.month, .day], from: date)
        let lMonth = lComps.month ?? 0
        let lDay = lComps.day ?? 0
        let isLeap = lComps.isLeapMonth ?? false
        if !isLeap {
            if (lMonth == 1 && (1 ... 3).contains(lDay))
                || (lMonth == 5 && lDay == 5)
                || (lMonth == 8 && lDay == 15)
            {
                return true
            }
        }

        return false
    }

    /// 获取指定日期的农历/节气/节日展示信息（优先级：节日 > 节气 > 农历初一 > 普通农历日）
    static func dayInfo(for date: Date) -> ChineseDayInfo {
        let gComps = gregorianCalendar.dateComponents([.year, .month, .day], from: date)
        let gYear = gComps.year ?? 2026
        let gMonth = gComps.month ?? 1
        let gDay = gComps.day ?? 1

        let lComps = chineseCalendar.dateComponents([.month, .day], from: date)
        let lMonth = lComps.month ?? 1
        let lDay = lComps.day ?? 1
        let isLeap = lComps.isLeapMonth ?? false

        // 1. 除夕判断（明天是正月初一）
        if let tomorrow = gregorianCalendar.date(byAdding: .day, value: 1, to: date) {
            let tomorrowLunar = chineseCalendar.dateComponents([.month, .day], from: tomorrow)
            if tomorrowLunar.month == 1, tomorrowLunar.day == 1, tomorrowLunar.isLeapMonth != true {
                return ChineseDayInfo(text: "除夕", kind: .festival)
            }
        }

        // 2. 农历节日（非闰月）
        if !isLeap, let lunarFestival = lunarFestivals[lMonth * 100 + lDay] {
            return ChineseDayInfo(text: lunarFestival, kind: .festival)
        }

        // 3. 公历节日
        if let solarFestival = solarFestivals[gMonth * 100 + gDay] {
            return ChineseDayInfo(text: solarFestival, kind: .festival)
        }

        // 4. 二十四节气
        if let term = solarTerm(year: gYear, month: gMonth, day: gDay) {
            return ChineseDayInfo(text: term, kind: .solarTerm)
        }

        // 5. 农历初一显示月份
        if lDay == 1, lMonth >= 1, lMonth <= lunarMonths.count {
            let monthText = isLeap ? "闰\(lunarMonths[lMonth - 1])" : lunarMonths[lMonth - 1]
            return ChineseDayInfo(text: monthText, kind: .lunarMonth)
        }

        // 6. 普通农历日期
        let dayText = (lDay >= 1 && lDay <= lunarDays.count) ? lunarDays[lDay - 1] : ""
        return ChineseDayInfo(text: dayText, kind: .lunarDay)
    }

    /// 计算 2000-2099 年指定公历日期是否为二十四节气
    private static func solarTerm(year: Int, month: Int, day: Int) -> String? {
        guard (2000 ... 2099).contains(year), (1 ... 12).contains(month) else {
            return nil
        }

        let y = year % 100
        let firstIndex = (month - 1) * 2
        let secondIndex = firstIndex + 1

        for index in [firstIndex, secondIndex] {
            let c = solarTermC21[index]
            let leapCount = (index < 2) ? ((y - 1) / 4) : (y / 4)
            let termDay = Int(Double(y) * 0.2422 + c) - leapCount
            if day == termDay {
                return solarTermNames[index]
            }
        }
        return nil
    }
}
