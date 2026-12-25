//
//  MonitorLiveActivityAttributes.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/24.
//

#if canImport(ActivityKit)
    import ActivityKit
    import Foundation

    @available(iOS 16.2, *)
    struct MonitorLiveActivityAttributes: ActivityAttributes {
        struct SnapshotItem: Codable, Hashable, Identifiable {
            let id: String
            let name: String
            let priceText: String
            let changeText: String
            let isUp: Bool
            let isFlat: Bool
            let sparkline: [Double]?

            init(id: String, name: String, priceText: String, changeText: String, isUp: Bool, isFlat: Bool, sparkline: [Double]? = nil) {
                self.id = id
                self.name = name
                self.priceText = priceText
                self.changeText = changeText
                self.isUp = isUp
                self.isFlat = isFlat
                self.sparkline = sparkline
            }
        }

        struct ContentState: Codable, Hashable {
            let items: [SnapshotItem]
            let activeIndex: Int
            let updatedTime: String
            let showInDynamicIsland: Bool
            let showInNotificationBar: Bool

            init(
                items: [SnapshotItem],
                activeIndex: Int,
                updatedTime: String,
                showInDynamicIsland: Bool = true,
                showInNotificationBar: Bool = true
            ) {
                self.items = items
                self.activeIndex = activeIndex
                self.updatedTime = updatedTime
                self.showInDynamicIsland = showInDynamicIsland
                self.showInNotificationBar = showInNotificationBar
            }
        }

        let title: String
    }
#endif
