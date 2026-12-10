//
//  WebsiteBackup.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/10.
//

import Foundation

/// 网址管理完整备份数据
struct WebsiteBackup: Codable {
    /// 备份格式版本
    let version: Int

    /// 导出时间
    let exportDate: Date

    /// 全部分组
    let groupNames: [String]

    /// 全部标签
    let tagNames: [String]

    /// 全部网址
    let websiteItems: [WebsiteItem]
}
