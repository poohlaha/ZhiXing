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
        }

        struct ContentState: Codable, Hashable {
            let items: [SnapshotItem]
            let activeIndex: Int
            let updatedTime: String
        }

        let title: String
    }
#endif
