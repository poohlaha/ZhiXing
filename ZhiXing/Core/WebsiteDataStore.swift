//
//  WebsiteDataStore.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/9.
//

import Foundation

/// 网址数据共享管理类
/// 统一管理网址、分组和标签数据，供不同页面共同使用
final class WebsiteDataStore {
    /// 全局共享实例
    static let shared = WebsiteDataStore()

    /// 分组数据本地存储键
    private let groupNamesKey = "website_group_names"

    /// 标签数据本地存储键
    private let tagNamesKey = "website_tag_names"

    /// 网址数据本地存储键
    private let websiteItemsKey = "website_items"

    /// 所有分组名称
    /// 每次分组数据发生变化时，自动保存到本地
    var groupNames: [String] = [] {
        didSet {
            saveGroupNames()
        }
    }

    /// 所有标签名称
    /// 每次标签数据发生变化时，自动保存到本地
    var tagNames: [String] = [] {
        didSet {
            saveTagNames()
        }
    }

    /// 所有网址数据
    /// 每次网址数据发生变化时，自动保存到本地
    var websiteItems: [WebsiteItem] = [] {
        didSet {
            saveWebsiteItems()
        }
    }

    /// 初始化共享数据管理类
    private init() {
        loadGroupNames()
        loadTagNames()
        loadWebsiteItems()
    }

    /// 从本地读取分组数据
    private func loadGroupNames() {
        groupNames = UserDefaults.standard.stringArray(
            forKey: groupNamesKey
        ) ?? []
    }

    /// 将分组数据保存到本地
    private func saveGroupNames() {
        UserDefaults.standard.set(
            groupNames,
            forKey: groupNamesKey
        )
    }

    /// 从本地读取标签数据
    private func loadTagNames() {
        tagNames = UserDefaults.standard.stringArray(
            forKey: tagNamesKey
        ) ?? []
    }

    /// 将标签数据保存到本地
    private func saveTagNames() {
        UserDefaults.standard.set(
            tagNames,
            forKey: tagNamesKey
        )
    }

    /// 从本地读取网址数据
    private func loadWebsiteItems() {
        guard let data = UserDefaults.standard.data(
            forKey: websiteItemsKey
        ) else {
            return
        }

        do {
            websiteItems = try JSONDecoder().decode(
                [WebsiteItem].self,
                from: data
            )
        } catch {
            print("读取网址数据失败：\(error)")
        }
    }

    /// 将网址数据保存到本地
    func saveWebsiteItems() {
        do {
            let data = try JSONEncoder().encode(websiteItems)

            UserDefaults.standard.set(
                data,
                forKey: websiteItemsKey
            )
        } catch {
            print("保存网址数据失败：\(error)")
        }
    }
}
