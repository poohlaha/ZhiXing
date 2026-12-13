//
//  HomeTodoDataStore.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/11.
//

import Foundation

/// 待办重复规则
enum HomeTodoRepeatRule: Codable, Equatable {
    case none
    case daily
    case weekdays
    /// 周末（周六、周日）
    case holidays
    /// 法定节假日（元旦、春节、清明、劳动节、端午、中秋、国庆）
    case legalHolidays
    /// 自定义星期（遵循 Calendar.weekday：1=周日, 2=周一, ..., 7=周六）
    case customWeekdays([Int])

    private enum CodingKeys: String, CodingKey {
        case type
        case days
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(String.self, forKey: .type)
        switch type {
        case "daily":
            self = .daily
        case "weekdays":
            self = .weekdays
        case "holidays", "weekends":
            self = .holidays
        case "legalHolidays":
            self = .legalHolidays
        case "customWeekdays":
            let days = try container.decodeIfPresent([Int].self, forKey: .days) ?? []
            let normalized = Array(Set(days.filter { (1 ... 7).contains($0) })).sorted()
            self = normalized.isEmpty ? .none : .customWeekdays(normalized)
        default:
            self = .none
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .none:
            try container.encode("none", forKey: .type)
        case .daily:
            try container.encode("daily", forKey: .type)
        case .weekdays:
            try container.encode("weekdays", forKey: .type)
        case .holidays:
            try container.encode("holidays", forKey: .type)
        case .legalHolidays:
            try container.encode("legalHolidays", forKey: .type)
        case let .customWeekdays(days):
            try container.encode("customWeekdays", forKey: .type)
            try container.encode(days, forKey: .days)
        }
    }

    /// 判断某一天是否命中该重复规则
    func matches(date: Date, calendar: Calendar = .current) -> Bool {
        let weekday = calendar.component(.weekday, from: date) // 1=周日, 2=周一 ... 7=周六
        switch self {
        case .none:
            return false
        case .daily:
            return true
        case .weekdays:
            return (2 ... 6).contains(weekday)
        case .holidays:
            return weekday == 1 || weekday == 7
        case .legalHolidays:
            return ChineseCalendarHelper.isLegalHoliday(date)
        case let .customWeekdays(days):
            return days.contains(weekday)
        }
    }

    /// 简短展示文案（用于列表标签）
    var shortDisplayText: String? {
        switch self {
        case .none:
            return nil
        case .daily:
            return "每天"
        case .weekdays:
            return "工作日"
        case .holidays:
            return "周末"
        case .legalHolidays:
            return "节假日"
        case let .customWeekdays(days):
            let orderedWeekdays = [2, 3, 4, 5, 6, 7, 1]
            let names: [Int: String] = [
                2: "一", 3: "二", 4: "三", 5: "四", 6: "五", 7: "六", 1: "日",
            ]
            let matched = orderedWeekdays.filter { days.contains($0) }
            if matched.count == 7 { return "每天" }
            if matched == [2, 3, 4, 5, 6] { return "工作日" }
            if matched == [7, 1] { return "周末" }
            let joined = matched.compactMap { names[$0] }.joined(separator: "、")
            return joined.isEmpty ? nil : "每周\(joined)"
        }
    }
}

/// 首页待办/随手记条目
struct HomeTodoItem: Codable, Identifiable {
    let id: UUID
    var title: String
    var isCompleted: Bool
    let createdAt: Date
    /// 归属日期（当 isAllDay == false 时，其时分部分即具体提醒/计划时间）
    var scheduledDate: Date
    /// 是否全天待办
    var isAllDay: Bool
    /// 是否开启系统通知栏提醒（全天默认 09:00，具体时间按设定时分）
    var reminderEnabled: Bool
    /// 重复规则
    var repeatRule: HomeTodoRepeatRule
    /// 重复待办按天记录的已完成日期键（yyyy-MM-dd）
    var completedDayKeys: [String]
    var completedAt: Date?

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case isCompleted
        case createdAt
        case scheduledDate
        case isAllDay
        case reminderEnabled
        case repeatRule
        case completedDayKeys
        case completedAt
    }

    init(
        id: UUID = UUID(),
        title: String,
        isCompleted: Bool = false,
        createdAt: Date = Date(),
        scheduledDate: Date? = nil,
        isAllDay: Bool = true,
        reminderEnabled: Bool = true,
        repeatRule: HomeTodoRepeatRule = .none,
        completedDayKeys: [String] = [],
        completedAt: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.isCompleted = isCompleted
        self.createdAt = createdAt
        self.scheduledDate = scheduledDate ?? createdAt
        self.isAllDay = isAllDay
        self.reminderEnabled = reminderEnabled
        self.repeatRule = repeatRule
        self.completedDayKeys = completedDayKeys
        self.completedAt = completedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        isCompleted = try container.decode(Bool.self, forKey: .isCompleted)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        scheduledDate = try container.decodeIfPresent(Date.self, forKey: .scheduledDate) ?? createdAt
        isAllDay = try container.decodeIfPresent(Bool.self, forKey: .isAllDay) ?? true
        reminderEnabled = try container.decodeIfPresent(Bool.self, forKey: .reminderEnabled) ?? true
        repeatRule = try container.decodeIfPresent(HomeTodoRepeatRule.self, forKey: .repeatRule) ?? .none
        completedDayKeys = try container.decodeIfPresent([String].self, forKey: .completedDayKeys) ?? []
        completedAt = try container.decodeIfPresent(Date.self, forKey: .completedAt)
    }

    /// 该条待办在指定日期是否需要出现
    func occurs(on date: Date, calendar: Calendar = .current) -> Bool {
        if repeatRule == .none {
            return calendar.isDate(scheduledDate, inSameDayAs: date)
        }
        let targetDay = calendar.startOfDay(for: date)
        let startDay = calendar.startOfDay(for: scheduledDate)
        guard targetDay >= startDay else {
            return false
        }
        return repeatRule.matches(date: targetDay, calendar: calendar)
    }

    /// 该条待办在指定日期是否已完成
    func isCompleted(on date: Date, calendar: Calendar = .current) -> Bool {
        if repeatRule == .none {
            return isCompleted
        }
        let key = HomeTodoDataStore.dayKey(for: date, calendar: calendar)
        return completedDayKeys.contains(key)
    }

    /// 展示用的时间文本（全天 / HH:mm）
    var timeDisplayText: String {
        if isAllDay {
            return "全天"
        }
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: scheduledDate)
    }
}

/// 待办筛选条件
enum HomeTodoFilter: Int {
    case all = 0
    case pending = 1
    case completed = 2
}

/// 日历单日待办状态
enum HomeTodoDayStatus {
    case none
    case hasPending
    case allCompleted
}

/// 按天分组的待办结构
struct HomeTodoDayGroup {
    let day: Date
    let items: [HomeTodoItem]
}

/// 首页待办本地存储
final class HomeTodoDataStore {
    static let shared = HomeTodoDataStore()

    /// 待办数据变更通知
    static let didChangeNotification = Notification.Name("HomeTodoDataStoreDidChange")

    private let storageKey = "homeTodoItems"

    private init() {}

    static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let y = comps.year ?? 0
        let m = comps.month ?? 0
        let d = comps.day ?? 0
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    /// 读取全部待办（未完成优先，其次按归属日期与创建时间倒序）
    func loadItems() -> [HomeTodoItem] {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let items = try? JSONDecoder().decode([HomeTodoItem].self, from: data)
        else {
            return []
        }

        return items.sorted { lhs, rhs in
            if lhs.isCompleted != rhs.isCompleted {
                return !lhs.isCompleted
            }
            if lhs.scheduledDate != rhs.scheduledDate {
                return lhs.scheduledDate > rhs.scheduledDate
            }
            return lhs.createdAt > rhs.createdAt
        }
    }

    /// 读取指定日期的待办（包含当天单次待办 + 命中当天的重复待办；未完成优先，有具体时间按时间升序）
    func loadTodayItems(on date: Date = Date(), calendar: Calendar = .current) -> [HomeTodoItem] {
        let matched = loadItems().filter { $0.occurs(on: date, calendar: calendar) }
        return sortItems(matched, for: date, calendar: calendar)
    }

    /// 全部未完成待办数（非重复未完成 + 今日命中的未完成重复待办）
    func pendingCount(on today: Date = Date(), calendar: Calendar = .current) -> Int {
        loadItems().filter { item in
            if item.repeatRule == .none {
                return !item.isCompleted
            }
            return item.occurs(on: today, calendar: calendar) && !item.isCompleted(on: today, calendar: calendar)
        }.count
    }

    /// 昨日及更早未完成待办数（仅统计一次性历史遗留待办）
    func overdueCount(before date: Date = Date(), calendar: Calendar = .current) -> Int {
        let startOfToday = calendar.startOfDay(for: date)
        return loadItems().filter {
            $0.repeatRule == .none && !$0.isCompleted && $0.scheduledDate < startOfToday
        }.count
    }

    /// 按日期和状态筛选后，按天倒序分组返回
    func loadGroupedItems(
        on selectedDate: Date? = nil,
        filter: HomeTodoFilter = .all,
        today: Date = Date(),
        calendar: Calendar = .current
    ) -> [HomeTodoDayGroup] {
        let allItems = loadItems()

        if let selectedDate {
            let dayStart = calendar.startOfDay(for: selectedDate)
            let dayItems = allItems.filter { item in
                guard item.occurs(on: dayStart, calendar: calendar) else { return false }
                let completed = item.isCompleted(on: dayStart, calendar: calendar)
                return matchesFilter(completed: completed, filter: filter)
            }
            guard !dayItems.isEmpty else { return [] }
            return [HomeTodoDayGroup(day: dayStart, items: sortItems(dayItems, for: dayStart, calendar: calendar))]
        }

        // 未选中具体日期时：
        // - 单次待办按其 scheduledDate 分组
        // - 重复待办若今天命中则归入今天，否则归入其起始日期
        let todayStart = calendar.startOfDay(for: today)
        var grouped: [Date: [HomeTodoItem]] = [:]

        for item in allItems {
            let bucketDay: Date
            if item.repeatRule == .none {
                bucketDay = calendar.startOfDay(for: item.scheduledDate)
            } else if item.occurs(on: todayStart, calendar: calendar) {
                bucketDay = todayStart
            } else {
                bucketDay = calendar.startOfDay(for: item.scheduledDate)
            }

            let completed = item.isCompleted(on: bucketDay, calendar: calendar)
            guard matchesFilter(completed: completed, filter: filter) else { continue }
            grouped[bucketDay, default: []].append(item)
        }

        return grouped
            .keys
            .sorted(by: >)
            .map { day in
                HomeTodoDayGroup(
                    day: day,
                    items: sortItems(grouped[day] ?? [], for: day, calendar: calendar)
                )
            }
    }

    /// 计算给定日期列表的待办状态映射（用于日历小圆点指示，支持重复规则）
    func dayStatusMap(for dates: [Date], calendar: Calendar = .current) -> [Date: HomeTodoDayStatus] {
        let allItems = loadItems()
        var result: [Date: HomeTodoDayStatus] = [:]

        for date in dates {
            let dayStart = calendar.startOfDay(for: date)
            let dayItems = allItems.filter { $0.occurs(on: dayStart, calendar: calendar) }
            guard !dayItems.isEmpty else { continue }
            if dayItems.contains(where: { !$0.isCompleted(on: dayStart, calendar: calendar) }) {
                result[dayStart] = .hasPending
            } else {
                result[dayStart] = .allCompleted
            }
        }
        return result
    }

    /// 新增待办
    @discardableResult
    func addItem(
        title: String,
        scheduledDate: Date = Date(),
        isAllDay: Bool = true,
        reminderEnabled: Bool = true,
        repeatRule: HomeTodoRepeatRule = .none
    ) -> HomeTodoItem? {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return nil
        }

        let newItem = HomeTodoItem(
            title: trimmed,
            scheduledDate: scheduledDate,
            isAllDay: isAllDay,
            reminderEnabled: reminderEnabled,
            repeatRule: repeatRule
        )
        var items = loadItems()
        items.insert(newItem, at: 0)
        persist(items)
        return newItem
    }

    /// 修改待办内容、归属日期、时间与重复规则
    @discardableResult
    func updateItem(
        id: UUID,
        title: String,
        scheduledDate: Date,
        isAllDay: Bool = true,
        reminderEnabled: Bool = true,
        repeatRule: HomeTodoRepeatRule = .none
    ) -> Bool {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return false
        }

        var items = loadItems()
        guard let index = items.firstIndex(where: { $0.id == id }) else {
            return false
        }
        items[index].title = trimmed
        items[index].scheduledDate = scheduledDate
        items[index].isAllDay = isAllDay
        items[index].reminderEnabled = reminderEnabled
        items[index].repeatRule = repeatRule
        persist(items)
        return true
    }

    /// 切换指定日期下的完成状态
    func toggleItem(id: UUID, on date: Date = Date(), calendar: Calendar = .current) {
        var items = loadItems()
        guard let index = items.firstIndex(where: { $0.id == id }) else {
            return
        }

        if items[index].repeatRule == .none {
            items[index].isCompleted.toggle()
            items[index].completedAt = items[index].isCompleted ? Date() : nil
        } else {
            let key = Self.dayKey(for: date, calendar: calendar)
            if let existingIndex = items[index].completedDayKeys.firstIndex(of: key) {
                items[index].completedDayKeys.remove(at: existingIndex)
            } else {
                items[index].completedDayKeys.append(key)
            }
        }
        persist(items)
    }

    /// 将历史待办顺延到今天
    func moveToToday(id: UUID, today: Date = Date(), calendar: Calendar = .current) {
        var items = loadItems()
        guard let index = items.firstIndex(where: { $0.id == id }) else {
            return
        }
        // 若设置了具体时间，顺延到今天时保留原来的时分
        if !items[index].isAllDay {
            let timeComps = calendar.dateComponents([.hour, .minute], from: items[index].scheduledDate)
            var todayComps = calendar.dateComponents([.year, .month, .day], from: today)
            todayComps.hour = timeComps.hour
            todayComps.minute = timeComps.minute
            items[index].scheduledDate = calendar.date(from: todayComps) ?? today
        } else {
            items[index].scheduledDate = today
        }
        items[index].isCompleted = false
        items[index].completedAt = nil
        persist(items)
    }

    /// 删除单条待办
    func deleteItem(id: UUID) {
        var items = loadItems()
        items.removeAll { $0.id == id }
        persist(items)
    }

    /// 清理所有已完成待办（仅清理一次性已完成待办，不误删重复规则待办）
    func clearCompleted() {
        var items = loadItems()
        items.removeAll { $0.repeatRule == .none && $0.isCompleted }
        persist(items)
    }

    /// 清理今日已完成待办（仅清理今日一次性已完成待办）
    func clearCompletedToday(on date: Date = Date(), calendar: Calendar = .current) {
        var items = loadItems()
        items.removeAll {
            $0.repeatRule == .none && $0.isCompleted && calendar.isDate($0.scheduledDate, inSameDayAs: date)
        }
        persist(items)
    }

    // MARK: - 私有辅助

    private func matchesFilter(completed: Bool, filter: HomeTodoFilter) -> Bool {
        switch filter {
        case .all:
            return true
        case .pending:
            return !completed
        case .completed:
            return completed
        }
    }

    private func sortItems(
        _ items: [HomeTodoItem],
        for date: Date,
        calendar: Calendar
    ) -> [HomeTodoItem] {
        items.sorted { lhs, rhs in
            let lhsDone = lhs.isCompleted(on: date, calendar: calendar)
            let rhsDone = rhs.isCompleted(on: date, calendar: calendar)
            if lhsDone != rhsDone {
                return !lhsDone
            }
            // 有具体时间的排在全天之前，并按时分升序
            if lhs.isAllDay != rhs.isAllDay {
                return !lhs.isAllDay
            }
            if !lhs.isAllDay && !rhs.isAllDay {
                let lComp = calendar.dateComponents([.hour, .minute], from: lhs.scheduledDate)
                let rComp = calendar.dateComponents([.hour, .minute], from: rhs.scheduledDate)
                let lMinutes = (lComp.hour ?? 0) * 60 + (lComp.minute ?? 0)
                let rMinutes = (rComp.hour ?? 0) * 60 + (rComp.minute ?? 0)
                if lMinutes != rMinutes {
                    return lMinutes < rMinutes
                }
            }
            return lhs.createdAt > rhs.createdAt
        }
    }

    private func persist(_ items: [HomeTodoItem]) {
        guard let data = try? JSONEncoder().encode(items) else {
            return
        }
        UserDefaults.standard.set(data, forKey: storageKey)
        TodoNotificationManager.shared.syncNotifications(for: items)
        NotificationCenter.default.post(name: Self.didChangeNotification, object: nil)
    }
}
