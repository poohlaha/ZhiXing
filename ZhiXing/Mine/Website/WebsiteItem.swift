//
//  WebsiteItem.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/9.
//

import Foundation

/// 网址数据模型
/// 保存网址的基本信息、分组、标签和收藏状态
struct WebsiteItem: Identifiable, Codable {
    /// 网址唯一标识
    var id: UUID

    /// 网址名称
    var name: String

    /// 网址链接
    var url: String

    /// 所属分组
    var groupName: String

    /// 关联的标签
    var tags: [String]

    /// 是否已收藏
    var isFavorite: Bool

    /// 创建网址数据
    init(
        id: UUID = UUID(),
        name: String,
        url: String,
        groupName: String = "",
        tags: [String] = [],
        isFavorite: Bool = false
    ) {
        self.id = id
        self.name = name
        self.url = url
        self.groupName = groupName
        self.tags = tags
        self.isFavorite = isFavorite
    }
}
