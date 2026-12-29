import Foundation

extension Notification.Name {
    static let appInteractionStyleDidChange = Notification.Name("ZhiXing.appInteractionStyleDidChange")
}

/// 下拉刷新动画样式
enum PullRefreshStyle: String, CaseIterable {
    case waterDrop
    case elastic
    case system

    var title: String {
        switch self {
        case .waterDrop: return "水滴下拉"
        case .elastic: return "弹性下拉"
        case .system: return "系统默认"
        }
    }

    var subtitle: String {
        switch self {
        case .waterDrop: return "越拉越细，拉断分离后刷新（ODRefresh 风格）"
        case .elastic: return "主题色顶边拉出弹性弧线，回弹旋转刷新"
        case .system: return "iOS 原生旋转菊花样式"
        }
    }

    var usesCustomShape: Bool {
        self == .waterDrop || self == .elastic
    }
}

/// 底部导航栏样式（默认 + 视频中的 9 款动效样式，已去掉「翻面选中」）
enum TabBarStyle: String, CaseIterable {
    case system
    case stretchPill
    case floatingIsland
    case elasticLine
    case frostedLens
    case orbitCenter
    case drawerBookmark
    case spotlight
    case splitIslands
    case inkDrop

    var title: String {
        switch self {
        case .system: return "默认样式"
        case .stretchPill: return "01 · 伸缩标签"
        case .floatingIsland: return "02 · 浮岛让位"
        case .elasticLine: return "03 · 弹线落点"
        case .frostedLens: return "04 · 磨砂透镜"
        case .orbitCenter: return "06 · 环轨居中"
        case .drawerBookmark: return "07 · 抽屉书签"
        case .spotlight: return "08 · 聚光追踪"
        case .splitIslands: return "09 · 双岛开合"
        case .inkDrop: return "10 · 墨滴相连"
        }
    }

    var subtitle: String {
        switch self {
        case .system: return "iOS 原生底部标签栏"
        case .stretchPill: return "选中项伸展成深色胶囊，展示图标与文字"
        case .floatingIsland: return "选中项浮起成主题色圆岛，文字在下方显现"
        case .elasticLine: return "底部弹线滑动并伴随圆点落位指示"
        case .frostedLens: return "半透明毛玻璃胶囊与凸起放大透镜"
        case .orbitCenter: return "柔和渐变高光圆角方块平滑滑移"
        case .drawerBookmark: return "彩色书签从托盘升起，选中项最高弹出"
        case .spotlight: return "顶部微光灯带与柔和梯形聚光束追踪"
        case .splitIslands: return "选中项独立裂变浮起为双岛开合布局"
        case .inkDrop: return "实心墨滴圆点带弹性过冲滑动跟随"
        }
    }

    var iconName: String {
        switch self {
        case .system: return "dock.rectangle"
        case .stretchPill: return "capsule.fill"
        case .floatingIsland: return "arrow.up.circle.fill"
        case .elasticLine: return "line.horizontal.3.decrease"
        case .frostedLens: return "circle.lefthalf.filled"
        case .orbitCenter: return "square.on.square"
        case .drawerBookmark: return "bookmark.fill"
        case .spotlight: return "light.overhead.left.fill"
        case .splitIslands: return "rectangle.split.2x1.fill"
        case .inkDrop: return "drop.circle.fill"
        }
    }
}

/// 全局页面加载动画样式（现有知行文字扫光 + 视频中的 6 种动效）
enum LoadingStyle: String, CaseIterable {
    case brandShimmer
    case bouncingDots
    case glowingRing
    case jellyBlob
    case waterDropFill
    case bloomingPetals
    case rocketLaunch

    var title: String {
        switch self {
        case .brandShimmer: return "知行文字"
        case .bouncingDots: return "01 · 弹跳三点"
        case .glowingRing: return "02 · 流光圆环"
        case .jellyBlob: return "03 · 果冻吞球"
        case .waterDropFill: return "06 · 水滴注满"
        case .bloomingPetals: return "09 · 花瓣绽放"
        case .rocketLaunch: return "10 · 火箭发射"
        }
    }

    var subtitle: String {
        switch self {
        case .brandShimmer: return "居中「知行」品牌文字从左向右扫光"
        case .bouncingDots: return "凹槽内三颗彩色圆球高弹回落，满百展现页面"
        case .glowingRing: return "发光渐变圆弧随百分比从 0% 顺时针充满圆环"
        case .jellyBlob: return "糖球从正上方落下被果冻顶凹吞并，Q 弹满百"
        case .waterDropFill: return "立体水滴落入玻璃球溅起水花，波浪注满 100%"
        case .bloomingPetals: return "渐变花瓣随加载进度一瓣一瓣弹性绽放"
        case .rocketLaunch: return "底部三段蓄力条全部充满后，火箭点火发射升空"
        }
    }

    var iconName: String {
        switch self {
        case .brandShimmer: return "textformat"
        case .bouncingDots: return "ellipsis.circle"
        case .glowingRing: return "circle.dashed"
        case .jellyBlob: return "face.smiling.inverse"
        case .waterDropFill: return "drop.fill"
        case .bloomingPetals: return "camera.macro"
        case .rocketLaunch: return "paperplane.fill"
        }
    }
}

/// 全局动效与交互样式统一配置（下拉刷新、底部导航样式、页面加载动效等集中收口）
final class AppInteractionStyleManager {
    static let shared = AppInteractionStyleManager()

    private let defaults = UserDefaults.standard
    private let refreshStyleKey = "interaction_pull_refresh_style_v1"
    private let tabBarStyleKey = "interaction_tab_bar_style_v1"
    private let loadingStyleKey = "interaction_loading_style_v1"

    private init() {}

    var refreshStyle: PullRefreshStyle {
        get {
            guard let raw = defaults.string(forKey: refreshStyleKey),
                  let style = PullRefreshStyle(rawValue: raw)
            else {
                return .waterDrop
            }
            return style
        }
        set {
            guard newValue != refreshStyle else { return }
            defaults.set(newValue.rawValue, forKey: refreshStyleKey)
            NotificationCenter.default.post(name: .appInteractionStyleDidChange, object: nil)
        }
    }

    var tabBarStyle: TabBarStyle {
        get {
            guard let raw = defaults.string(forKey: tabBarStyleKey),
                  let style = TabBarStyle(rawValue: raw)
            else {
                return .system
            }
            return style
        }
        set {
            guard newValue != tabBarStyle else { return }
            defaults.set(newValue.rawValue, forKey: tabBarStyleKey)
            NotificationCenter.default.post(name: .appInteractionStyleDidChange, object: nil)
        }
    }

    var loadingStyle: LoadingStyle {
        get {
            guard let raw = defaults.string(forKey: loadingStyleKey),
                  let style = LoadingStyle(rawValue: raw)
            else {
                return .brandShimmer
            }
            return style
        }
        set {
            guard newValue != loadingStyle else { return }
            defaults.set(newValue.rawValue, forKey: loadingStyleKey)
            NotificationCenter.default.post(name: .appInteractionStyleDidChange, object: nil)
        }
    }
}
