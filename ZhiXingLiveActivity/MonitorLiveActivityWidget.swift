//
//  MonitorLiveActivityWidget.swift
//  ZhiXingLiveActivity
//
//  Created by Smile on 2026/12/24.
//

import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

/// 桌面小组件分页存储（因 iOS WidgetKit 不支持 ScrollView，使用交互式上下翻页按钮浏览全部盯盘标的）
private enum MonitorWidgetPageStore {
    static let key = "ZhiXing.Widget.MonitorPage.v1"

    static func loadPage() -> Int {
        if let shared = UserDefaults(suiteName: "group.com.personal.ZhiXing"),
           shared.object(forKey: key) != nil
        {
            return max(0, shared.integer(forKey: key))
        }
        #if targetEnvironment(simulator)
            if let str = try? String(contentsOfFile: "/tmp/zhixing_widget_page.txt", encoding: .utf8),
               let v = Int(str.trimmingCharacters(in: .whitespacesAndNewlines))
            {
                return max(0, v)
            }
        #endif
        return max(0, UserDefaults.standard.integer(forKey: key))
    }

    static func savePage(_ page: Int) {
        let safe = max(0, page)
        if let shared = UserDefaults(suiteName: "group.com.personal.ZhiXing") {
            shared.set(safe, forKey: key)
            shared.synchronize()
        }
        #if targetEnvironment(simulator)
            try? "\(safe)".write(toFile: "/tmp/zhixing_widget_page.txt", atomically: true, encoding: .utf8)
        #endif
        UserDefaults.standard.set(safe, forKey: key)
    }
}

@available(iOS 17.0, *)
struct MonitorWidgetPageIntent: AppIntent {
    static var title: LocalizedStringResource = "切换盯盘页"

    @Parameter(title: "翻页步长")
    var delta: Int

    @Parameter(title: "总页数")
    var totalPages: Int

    init() {
        delta = 1
        totalPages = 1
    }

    init(delta: Int, totalPages: Int) {
        self.delta = delta
        self.totalPages = max(1, totalPages)
    }

    func perform() async throws -> some IntentResult {
        let cur = MonitorWidgetPageStore.loadPage()
        let pages = max(1, totalPages)
        let next = (cur + delta + pages) % pages
        MonitorWidgetPageStore.savePage(next)
        return .result()
    }
}

/// 桌面小组件迷你分时走势曲线
private struct WidgetSparklineView: View {
    let values: [Double]
    let color: Color

    var body: some View {
        GeometryReader { geo in
            if values.count >= 2 {
                let minV = values.min() ?? 0
                let maxV = values.max() ?? 1
                let span = max(maxV - minV, 1e-6)
                let w = geo.size.width
                let h = geo.size.height
                let padY: CGFloat = 2
                let usableH = max(2, h - padY * 2)

                let linePath = Path { path in
                    for (idx, v) in values.enumerated() {
                        let x = w * CGFloat(idx) / CGFloat(values.count - 1)
                        let y = padY + usableH * (1.0 - CGFloat((v - minV) / span))
                        if idx == 0 {
                            path.move(to: CGPoint(x: x, y: y))
                        } else {
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                    }
                }
                let areaPath = Path { path in
                    path.addPath(linePath)
                    path.addLine(to: CGPoint(x: w, y: h))
                    path.addLine(to: CGPoint(x: 0, y: h))
                    path.closeSubpath()
                }
                ZStack {
                    areaPath.fill(
                        LinearGradient(
                            colors: [color.opacity(0.24), color.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    linePath.stroke(color, style: StrokeStyle(lineWidth: 1.3, lineCap: .round, lineJoin: .round))
                }
            } else {
                Path { path in
                    let midY = geo.size.height * 0.5
                    path.move(to: CGPoint(x: 0, y: midY))
                    path.addLine(to: CGPoint(x: geo.size.width, y: midY))
                }
                .stroke(Color.secondary.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [2.5, 2.5]))
            }
        }
    }
}

@main
struct ZhiXingLiveActivityBundle: WidgetBundle {
    var body: some Widget {
        // 仅保留灵动岛与通知栏实时活动（已关闭桌面小组件）
        MonitorLiveActivityWidget()
    }
}

/// 桌面实时盯盘小组件（自动读取共享盯盘快照 / Live Activity 实时行情，支持小/中/大尺寸）
struct MonitorStaticEntry: TimelineEntry {
    let date: Date
    let items: [MonitorLiveActivityAttributes.SnapshotItem]
    let updatedTime: String
    let pageIndex: Int
}

struct MonitorStaticProvider: TimelineProvider {
    private func loadCurrentEntry() -> MonitorStaticEntry {
        let page = MonitorWidgetPageStore.loadPage()
        // 1. 优先读取 App Group 共享容器文件（真机配置签名团队后实时同步）
        if let groupURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.personal.ZhiXing"),
           let data = try? Data(contentsOf: groupURL.appendingPathComponent("monitor_snapshot.json")),
           let state = try? JSONDecoder().decode(MonitorLiveActivityAttributes.ContentState.self, from: data),
           !state.items.isEmpty
        {
            return MonitorStaticEntry(date: Date(), items: state.items, updatedTime: state.updatedTime, pageIndex: page)
        }
        // 2. 模拟器环境读取共享 /tmp 快照（免开发者证书 App Group 限制）
        #if targetEnvironment(simulator)
            if let data = try? Data(contentsOf: URL(fileURLWithPath: "/tmp/zhixing_monitor_snapshot.json")),
               let state = try? JSONDecoder().decode(MonitorLiveActivityAttributes.ContentState.self, from: data),
               !state.items.isEmpty
            {
                return MonitorStaticEntry(date: Date(), items: state.items, updatedTime: state.updatedTime, pageIndex: page)
            }
        #endif
        // 3. 备选读取共享 UserDefaults 快照
        if let shared = UserDefaults(suiteName: "group.com.personal.ZhiXing"),
           let data = shared.data(forKey: "ZhiXing.Widget.MonitorSnapshot.v1"),
           let state = try? JSONDecoder().decode(MonitorLiveActivityAttributes.ContentState.self, from: data),
           !state.items.isEmpty
        {
            return MonitorStaticEntry(date: Date(), items: state.items, updatedTime: state.updatedTime, pageIndex: page)
        }
        // 4. 兜底读取当前活跃的 Live Activity 状态
        if let liveState = Activity<MonitorLiveActivityAttributes>.activities.first?.content.state,
           !liveState.items.isEmpty
        {
            return MonitorStaticEntry(date: Date(), items: liveState.items, updatedTime: liveState.updatedTime, pageIndex: page)
        }
        return MonitorStaticEntry(date: Date(), items: [], updatedTime: "", pageIndex: 0)
    }

    func placeholder(in _: Context) -> MonitorStaticEntry {
        MonitorStaticEntry(date: Date(), items: [], updatedTime: "", pageIndex: 0)
    }

    func getSnapshot(in _: Context, completion: @escaping (MonitorStaticEntry) -> Void) {
        completion(loadCurrentEntry())
    }

    func getTimeline(in _: Context, completion: @escaping (Timeline<MonitorStaticEntry>) -> Void) {
        let entry = loadCurrentEntry()
        let nextRefresh = Date().addingTimeInterval(60)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

struct MonitorStaticWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: MonitorStaticEntry

    var body: some View {
        if entry.items.isEmpty {
            VStack(spacing: 6) {
                Image(systemName: "waveform.path.ecg")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(.orange)
                Text("知行实时盯盘")
                    .font(.system(size: 13, weight: .semibold))
                Text("点击打开查看行情")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }
            .widgetURL(URL(string: "zhixing://monitor"))
        } else {
            let maxRows = family == .systemSmall ? 2 : (family == .systemLarge ? 7 : 3)
            let totalPages = max(1, Int(ceil(Double(entry.items.count) / Double(maxRows))))
            let safePage = entry.pageIndex % totalPages
            let startIdx = safePage * maxRows
            let visibleItems = Array(entry.items.dropFirst(startIdx).prefix(maxRows))

            VStack(alignment: .leading, spacing: family == .systemSmall ? 6 : 8) {
                HStack(spacing: 5) {
                    Image(systemName: "waveform.path.ecg")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.orange)
                    Text(family == .systemSmall ? "实时盯盘" : "知行 · 实时盯盘")
                        .font(.system(size: 12.5, weight: .semibold))
                    Spacer()
                    if totalPages > 1 {
                        if #available(iOS 17.0, *) {
                            HStack(spacing: 4) {
                                Button(intent: MonitorWidgetPageIntent(delta: -1, totalPages: totalPages)) {
                                    Image(systemName: "chevron.up")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(.primary.opacity(0.75))
                                        .frame(width: 28, height: 24)
                                        .background(Color.primary.opacity(0.06))
                                        .clipShape(RoundedRectangle(cornerRadius: 6))
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                Text("\(safePage + 1)/\(totalPages)")
                                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                    .foregroundColor(.secondary)
                                    .frame(minWidth: 24)
                                Button(intent: MonitorWidgetPageIntent(delta: 1, totalPages: totalPages)) {
                                    Image(systemName: "chevron.down")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(.primary.opacity(0.75))
                                        .frame(width: 28, height: 24)
                                        .background(Color.primary.opacity(0.06))
                                        .clipShape(RoundedRectangle(cornerRadius: 6))
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    } else if !entry.updatedTime.isEmpty, family != .systemSmall {
                        Text(entry.updatedTime)
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.bottom, 2)
                ForEach(visibleItems, id: \.id) { item in
                    Link(destination: widgetQuoteURL(for: item.id)) {
                        HStack(spacing: 6) {
                            Text(item.name)
                                .font(.system(size: family == .systemSmall ? 12 : 13, weight: .medium))
                                .foregroundColor(.primary)
                                .lineLimit(1)
                            Spacer(minLength: 4)
                            if family != .systemSmall {
                                WidgetSparklineView(
                                    values: item.sparkline ?? [],
                                    color: item.isFlat ? .secondary : (item.isUp ? Color(red: 0.90, green: 0.28, blue: 0.26) : Color(red: 0.14, green: 0.68, blue: 0.42))
                                )
                                .frame(width: 50, height: 20)
                                Text(item.priceText)
                                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                                    .foregroundColor(.secondary)
                                    .lineLimit(1)
                            }
                            Text(item.changeText)
                                .font(.system(size: family == .systemSmall ? 12 : 12.5, weight: .semibold, design: .monospaced))
                                .foregroundColor(item.isFlat ? .secondary : (item.isUp ? Color(red: 0.90, green: 0.28, blue: 0.26) : Color(red: 0.14, green: 0.68, blue: 0.42)))
                                .frame(minWidth: family == .systemSmall ? 48 : 56, alignment: .trailing)
                        }
                        .padding(.vertical, 1)
                    }
                }
                Spacer(minLength: 0)
            }
            .widgetURL(family == .systemSmall ? widgetQuoteURL(for: visibleItems.first?.id ?? entry.items.first?.id) : nil)
        }
    }

    private func widgetQuoteURL(for id: String?) -> URL {
        guard let id, !id.isEmpty,
              let encoded = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "zhixing://quote/\(encoded)")
        else {
            return URL(string: "zhixing://monitor")!
        }
        return url
    }
}

struct MonitorStaticWidget: Widget {
    let kind: String = "ZhiXingMonitorStaticWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: MonitorStaticProvider()) { entry in
            let content = MonitorStaticWidgetView(entry: entry)
            if #available(iOS 17.0, *) {
                content.containerBackground(.background, for: .widget)
            } else {
                content
            }
        }
        .configurationDisplayName("知行实时盯盘")
        .description("实时展示知行自选盯盘行情，点击直达标的详情。")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct MonitorLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: MonitorLiveActivityAttributes.self) { context in
            if !context.state.showInNotificationBar {
                EmptyView()
            } else {
                // 锁屏与通知横幅视图（最多展示 4 条盯盘标的，点击直接打开 App）
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "waveform.path.ecg")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.orange)
                        Text("知行 · 实时盯盘")
                            .font(.system(size: 13, weight: .semibold))
                        Spacer()
                        Text(context.isStale ? "\(context.state.updatedTime) · 后台暂未更新" : context.state.updatedTime)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(context.isStale ? .orange : .secondary)
                    }
                    ForEach(context.state.items) { item in
                        Link(destination: quoteURL(for: item.id)) {
                            HStack {
                                Text(item.name)
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundColor(.primary)
                                    .lineLimit(1)
                                Spacer()
                                Text(item.priceText)
                                    .font(.system(size: 13.5, weight: .medium, design: .monospaced))
                                    .foregroundColor(.primary)
                                Text(item.changeText)
                                    .font(.system(size: 13.5, weight: .semibold, design: .monospaced))
                                    .foregroundColor(changeColor(for: item))
                                    .frame(minWidth: 64, alignment: .trailing)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .widgetURL(quoteURL(for: context.state.items.first?.id))
            }
        } dynamicIsland: { context in
            let items = context.state.items
            let idx = items.isEmpty ? 0 : (context.state.activeIndex % items.count)
            let active = items.isEmpty ? nil : items[idx]
            let showIsland = context.state.showInDynamicIsland

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    if showIsland {
                        HStack(spacing: 4) {
                            Image(systemName: "waveform.path.ecg")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(.orange)
                            Text("实时盯盘")
                                .font(.system(size: 12.5, weight: .semibold))
                        }
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if showIsland {
                        Text(context.isStale ? "\(context.state.updatedTime) · 后台暂未更新" : context.state.updatedTime)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(context.isStale ? .orange : .secondary)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if showIsland {
                        VStack(spacing: 6) {
                            ForEach(items) { item in
                                Link(destination: quoteURL(for: item.id)) {
                                    HStack {
                                        Text(item.name)
                                            .font(.system(size: 13.5, weight: .medium))
                                            .foregroundColor(.primary)
                                            .lineLimit(1)
                                        Spacer()
                                        Text(item.priceText)
                                            .font(.system(size: 13, design: .monospaced))
                                            .foregroundColor(.secondary)
                                        Text(item.changeText)
                                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                            .foregroundColor(changeColor(for: item))
                                            .frame(minWidth: 62, alignment: .trailing)
                                    }
                                }
                            }
                        }
                        .padding(.top, 4)
                    }
                }
            } compactLeading: {
                if showIsland {
                    HStack(spacing: 3) {
                        Image(systemName: "waveform.path.ecg")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(.orange)
                        Text(shortName(active?.name ?? "盯盘"))
                            .font(.system(size: 11.5, weight: .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                }
            } compactTrailing: {
                if showIsland {
                    if let active {
                        Text(active.changeText)
                            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                            .foregroundColor(changeColor(for: active))
                    } else {
                        Text("--")
                            .font(.system(size: 11.5))
                            .foregroundColor(.secondary)
                    }
                }
            } minimal: {
                if showIsland {
                    if let active {
                        VStack(spacing: 0.5) {
                            Text(String(shortName(active.name).prefix(2)))
                                .font(.system(size: 7.5, weight: .semibold))
                                .foregroundColor(.white.opacity(0.9))
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                            Text(active.changeText)
                                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                .foregroundColor(changeColor(for: active))
                                .lineLimit(1)
                                .minimumScaleFactor(0.55)
                        }
                    } else {
                        Image(systemName: "waveform.path.ecg")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.orange)
                    }
                }
            }
            .widgetURL(showIsland ? quoteURL(for: active?.id) : nil)
        }
    }

    private func quoteURL(for id: String?) -> URL {
        if let id, !id.isEmpty, let encoded = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
           let u = URL(string: "zhixing://quote/\(encoded)")
        {
            return u
        }
        return URL(string: "zhixing://monitor")!
    }

    private func changeColor(for item: MonitorLiveActivityAttributes.SnapshotItem) -> Color {
        if item.isFlat { return .secondary }
        return item.isUp ? Color(red: 0.90, green: 0.25, blue: 0.22) : Color(red: 0.14, green: 0.68, blue: 0.42)
    }

    private func shortName(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.count <= 8 { return trimmed }
        return String(trimmed.prefix(8))
    }
}
