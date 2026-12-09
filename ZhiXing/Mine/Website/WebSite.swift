//
//  WebSite.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/9.
//

// 网址数据模型
import Foundation

/// Codable：让网址对象可以转换成 JSON 数据，方便保存到 UserDefaults
/// Identifiable：让每条网址都有唯一 ID，方便列表管理
struct Website: Codable, Identifiable {
    /// 唯一标识, 删除时使用
    var id: UUID = .init()

    /// 网址名称
    var name: String

    /// 网址地址
    var url: String

    /// 是否显示原生导航栏，默认显示
    var showsNavigationBar: Bool = true
}
