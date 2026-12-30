//
//  FundDiscussionService.swift
//  ZhiXing
//
//  基金讨论区真实数据服务（东方财富/天天基金吧实时帖子、基金经理/官方动态、帖子正文、多图、评论区）
//

import UIKit

enum FundDiscussionTab: Int, CaseIterable {
    case recommended = 0
    case latest = 1
    case manager = 2

    var title: String {
        switch self {
        case .recommended: return "推荐"
        case .latest: return "最新"
        case .manager: return "基金经理"
        }
    }
}

struct FundDiscussionReplyPreview {
    let author: String
    let content: String
}

struct FundDiscussionPost {
    let id: String
    let title: String
    let excerpt: String
    let fullBody: String
    let authorName: String
    let authorTag: String?
    let authorAvatarURL: String?
    let publishTimeText: String
    let locationText: String?
    let readCount: Int
    let commentCount: Int
    let likeCount: Int
    let imageURLs: [String]
    let hashtag: String?
    let isPinned: Bool
    let isOfficialOrManager: Bool
    let hotReplies: [FundDiscussionReplyPreview]
    let webURL: String?
}

struct FundDiscussionComment {
    let id: String
    let authorName: String
    let authorAvatarURL: String?
    let isPostAuthor: Bool
    let content: String
    let timeText: String
    let locationText: String?
    let likeCount: Int
}

struct FundDiscussionDetailPayload {
    let fullBody: String
    let excerpt: String
    let imageURLs: [String]
    let readCount: Int
    let likeCount: Int
    let locationText: String?
    let hashtag: String?
    let comments: [FundDiscussionComment]
}

// MARK: - 讨论区未读红点状态存储（按基金代码记录最新已看帖子 ID）

final class FundDiscussionReadStore {
    static let shared = FundDiscussionReadStore()
    static let didChangeNotification = Notification.Name("FundDiscussionReadStoreDidChange")

    private func key(for fundCode: String) -> String {
        "zhixing.fund.discussion.lastSeenPostId.\(fundCode.filter(\.isNumber))"
    }

    func lastSeenPostId(for fundCode: String) -> String? {
        let k = key(for: fundCode)
        return UserDefaults.standard.string(forKey: k)
    }

    func markSeen(fundCode: String, latestPostId: String) {
        let clean = fundCode.filter(\.isNumber)
        guard !clean.isEmpty, !latestPostId.isEmpty else { return }
        if lastSeenPostId(for: clean) != latestPostId {
            UserDefaults.standard.set(latestPostId, forKey: key(for: clean))
            NotificationCenter.default.post(name: Self.didChangeNotification, object: clean)
        }
    }
}

final class FundDiscussionService {
    static let shared = FundDiscussionService()

    private let session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 10
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: cfg)
    }()

    /// 轻量探测该基金讨论区最新一篇帖子 ID（用于详情页左下角讨论区图标未读小红点判断）
    func fetchLatestPostId(fundCode: String, completion: @escaping (String?) -> Void) {
        let cleanCode = fundCode.filter(\.isNumber)
        guard cleanCode.count == 6,
              let url = URL(string: "https://gbapi.eastmoney.com/webarticlelist/api/Article/Articlelist?code=of\(cleanCode)&sorttype=0&p=1&ps=3&plat=Web&version=100")
        else {
            DispatchQueue.main.async { completion(nil) }
            return
        }
        var req = URLRequest(url: url)
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")
        req.setValue("https://mguba.eastmoney.com/", forHTTPHeaderField: "Referer")
        session.dataTask(with: req) { data, _, _ in
            var latestId: String?
            if let data,
               let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let rows = root["re"] as? [[String: Any]]
            {
                // 优先取第一条非置顶最新帖 ID
                let candidate = rows.first(where: { (($0["post_top_status"] as? Int) ?? 0) == 0 }) ?? rows.first
                if let pid = candidate?["post_id"] {
                    let s = "\(pid)"
                    if !s.isEmpty { latestId = s }
                }
            }
            DispatchQueue.main.async { completion(latestId) }
        }.resume()
    }

    /// 拉取指定基金代码的讨论区帖子（支持 推荐 / 最新 / 基金经理）
    func fetchPosts(
        fundCode: String,
        fundName: String,
        tab: FundDiscussionTab,
        managerNames: [String],
        completion: @escaping ([FundDiscussionPost]) -> Void
    ) {
        let cleanCode = fundCode.filter(\.isNumber)
        guard cleanCode.count == 6 else {
            DispatchQueue.main.async { completion([]) }
            return
        }

        // 东方财富基金吧移动接口（of<6位代码>），支持按最新/热度/官方公告过滤
        let sortType: Int
        switch tab {
        case .recommended: sortType = 1 // 热度/推荐
        case .latest: sortType = 0 // 最新发布
        case .manager: sortType = 2 // 官方/资讯/经理观点
        }

        // 优先调用东方财富移动端股吧/基金吧列表接口
        let barCode = "of\(cleanCode)"
        let urlStr = "https://gbapi.eastmoney.com/webarticlelist/api/Article/Articlelist?code=\(barCode)&sorttype=\(sortType)&p=1&ps=25&plat=Web&version=100"
        guard let url = URL(string: urlStr) else {
            DispatchQueue.main.async { completion([]) }
            return
        }

        var req = URLRequest(url: url)
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15", forHTTPHeaderField: "User-Agent")
        req.setValue("https://mguba.eastmoney.com/", forHTTPHeaderField: "Referer")

        session.dataTask(with: req) { [weak self] data, _, _ in
            guard let self else { return }
            let parsed = self.parseEastmoneyList(data: data, fundCode: cleanCode, fundName: fundName, tab: tab, managerNames: managerNames)
            if !parsed.isEmpty {
                // 并发补全前 8 条帖子的真实正文摘要、配图、真实点赞数、IP属地、话题标签与热评预览
                self.enrichTopPosts(parsed, fundName: fundName, limit: 8) { enriched in
                    DispatchQueue.main.async { completion(enriched) }
                }
                return
            }

            // 兜底：若 gbapi 无返回或 tab == .manager 无官方帖，拉取移动端基金公告/机构观点/基金吧 HTML 列表
            self.fetchFallbackPosts(fundCode: cleanCode, fundName: fundName, tab: tab, managerNames: managerNames, completion: completion)
        }.resume()
    }

    /// 构造东方财富移动端表单 POST 请求（GET 接口会返回系统繁忙，POST 附带 Iphone/EastMoney 参数稳定返回完整 JSON）
    private func makePostFormRequest(urlString: String, params: [String: String]) -> URLRequest? {
        guard let url = URL(string: urlString) else { return nil }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15", forHTTPHeaderField: "User-Agent")
        req.setValue("https://guba.eastmoney.com/", forHTTPHeaderField: "Referer")
        var comps = URLComponents()
        comps.queryItems = params.map { URLQueryItem(name: $0.key, value: $0.value) }
        req.httpBody = comps.percentEncodedQuery?.data(using: .utf8)
        return req
    }

    /// 并发补全列表前 N 条帖子的正文摘要、配图、点赞数与热评预览（使列表卡片完整还原设计稿）
    private func enrichTopPosts(
        _ posts: [FundDiscussionPost],
        fundName: String,
        limit: Int,
        completion: @escaping ([FundDiscussionPost]) -> Void
    ) {
        let count = min(limit, posts.count)
        guard count > 0 else {
            completion(posts)
            return
        }
        var updated = posts
        let lock = NSLock()
        let group = DispatchGroup()

        for idx in 0 ..< count {
            let post = posts[idx]
            guard !post.isPinned else { continue }

            // 1. 拉取单帖正文摘要 + 配图 + 点赞 + 属地 + 话题
            if let contentReq = makePostFormRequest(
                urlString: "https://gbapi.eastmoney.com/content/api/Post/ArticleContent",
                params: [
                    "postid": post.id,
                    "plat": "Iphone",
                    "version": "10010000",
                    "product": "EastMoney",
                    "deviceid": "zhixing",
                ]
            ) {
                group.enter()
                session.dataTask(with: contentReq) { data, _, _ in
                    defer { group.leave() }
                    guard let parsedContent = Self.parseArticleContentJSON(data: data, fallbackTitle: post.title, fundName: fundName) else { return }
                    lock.lock()
                    let cur = updated[idx]
                    updated[idx] = FundDiscussionPost(
                        id: cur.id,
                        title: cur.title,
                        excerpt: parsedContent.excerpt.isEmpty ? cur.excerpt : parsedContent.excerpt,
                        fullBody: parsedContent.fullBody.isEmpty ? cur.fullBody : parsedContent.fullBody,
                        authorName: cur.authorName,
                        authorTag: cur.authorTag,
                        authorAvatarURL: cur.authorAvatarURL,
                        publishTimeText: cur.publishTimeText,
                        locationText: parsedContent.locationText ?? cur.locationText,
                        readCount: max(cur.readCount, parsedContent.readCount),
                        commentCount: cur.commentCount,
                        likeCount: max(cur.likeCount, parsedContent.likeCount),
                        imageURLs: parsedContent.imageURLs.isEmpty ? cur.imageURLs : parsedContent.imageURLs,
                        hashtag: parsedContent.hashtag ?? cur.hashtag,
                        isPinned: cur.isPinned,
                        isOfficialOrManager: cur.isOfficialOrManager,
                        hotReplies: cur.hotReplies,
                        webURL: cur.webURL
                    )
                    lock.unlock()
                }.resume()
            }

            // 2. 若有评论，并发拉取前 2 条热评用于列表热评预览块
            if post.commentCount > 0,
               let replyReq = makePostFormRequest(
                   urlString: "https://gbapi.eastmoney.com/reply/api/Reply/ArticleNewReplyList",
                   params: [
                       "postid": post.id,
                       "sort": "1",
                       "sorttype": "1",
                       "p": "1",
                       "ps": "5",
                       "plat": "Iphone",
                       "version": "10010000",
                       "product": "EastMoney",
                       "deviceid": "zhixing",
                   ]
               )
            {
                group.enter()
                session.dataTask(with: replyReq) { data, _, _ in
                    defer { group.leave() }
                    let comments = Self.parseReplyListJSON(data: data, postAuthorName: post.authorName)
                    guard !comments.isEmpty else { return }
                    let previews = comments.prefix(2).map { FundDiscussionReplyPreview(author: $0.authorName, content: $0.content) }
                    lock.lock()
                    let cur = updated[idx]
                    updated[idx] = FundDiscussionPost(
                        id: cur.id,
                        title: cur.title,
                        excerpt: cur.excerpt,
                        fullBody: cur.fullBody,
                        authorName: cur.authorName,
                        authorTag: cur.authorTag,
                        authorAvatarURL: cur.authorAvatarURL,
                        publishTimeText: cur.publishTimeText,
                        locationText: cur.locationText,
                        readCount: cur.readCount,
                        commentCount: max(cur.commentCount, comments.count),
                        likeCount: cur.likeCount,
                        imageURLs: cur.imageURLs,
                        hashtag: cur.hashtag,
                        isPinned: cur.isPinned,
                        isOfficialOrManager: cur.isOfficialOrManager,
                        hotReplies: previews,
                        webURL: cur.webURL
                    )
                    lock.unlock()
                }.resume()
            }
        }

        group.notify(queue: .main) {
            completion(updated)
        }
    }

    /// 拉取单篇帖子详情正文、多图与评论列表
    func fetchPostDetail(
        post: FundDiscussionPost,
        fundCode: String,
        fundName: String = "",
        completion: @escaping (FundDiscussionDetailPayload) -> Void
    ) {
        let cleanCode = fundCode.filter(\.isNumber)
        let group = DispatchGroup()
        let lock = NSLock()

        var resolvedBody = post.fullBody.isEmpty ? post.excerpt : post.fullBody
        var resolvedExcerpt = post.excerpt
        var resolvedImages = post.imageURLs
        var resolvedReads = post.readCount
        var resolvedLikes = post.likeCount
        var resolvedLocation = post.locationText
        var resolvedHashtag = post.hashtag
        var resolvedComments: [FundDiscussionComment] = []

        // 1. 拉取帖子完整正文与配图（POST 表单模式）
        if let req = makePostFormRequest(
            urlString: "https://gbapi.eastmoney.com/content/api/Post/ArticleContent",
            params: [
                "postid": post.id,
                "plat": "Iphone",
                "version": "10010000",
                "product": "EastMoney",
                "deviceid": "zhixing",
            ]
        ) {
            group.enter()
            session.dataTask(with: req) { data, _, _ in
                defer { group.leave() }
                guard let parsed = Self.parseArticleContentJSON(data: data, fallbackTitle: post.title, fundName: fundName) else { return }
                lock.lock()
                if !parsed.fullBody.isEmpty { resolvedBody = parsed.fullBody }
                if !parsed.excerpt.isEmpty { resolvedExcerpt = parsed.excerpt }
                if !parsed.imageURLs.isEmpty {
                    resolvedImages = Array(NSOrderedSet(array: resolvedImages + parsed.imageURLs)) as? [String] ?? resolvedImages
                }
                if parsed.readCount > resolvedReads { resolvedReads = parsed.readCount }
                if parsed.likeCount > resolvedLikes { resolvedLikes = parsed.likeCount }
                if let loc = parsed.locationText, !loc.isEmpty { resolvedLocation = loc }
                if let tag = parsed.hashtag, !tag.isEmpty { resolvedHashtag = tag }
                lock.unlock()
            }.resume()
        }

        // 2. 拉取帖子评论列表（POST 表单模式）
        if let req = makePostFormRequest(
            urlString: "https://gbapi.eastmoney.com/reply/api/Reply/ArticleNewReplyList",
            params: [
                "postid": post.id,
                "sort": "1",
                "sorttype": "1",
                "p": "1",
                "ps": "30",
                "plat": "Iphone",
                "version": "10010000",
                "product": "EastMoney",
                "deviceid": "zhixing",
            ]
        ) {
            group.enter()
            session.dataTask(with: req) { data, _, _ in
                defer { group.leave() }
                let comments = Self.parseReplyListJSON(data: data, postAuthorName: post.authorName)
                lock.lock()
                resolvedComments = comments
                lock.unlock()
            }.resume()
        }

        group.notify(queue: .main) {
            if resolvedComments.isEmpty, !post.hotReplies.isEmpty {
                resolvedComments = post.hotReplies.enumerated().map { idx, r in
                    FundDiscussionComment(
                        id: "preview_\(idx)",
                        authorName: r.author,
                        authorAvatarURL: nil,
                        isPostAuthor: r.author == post.authorName,
                        content: r.content,
                        timeText: "刚刚",
                        locationText: nil,
                        likeCount: 0
                    )
                }
            }
            _ = cleanCode
            completion(FundDiscussionDetailPayload(
                fullBody: resolvedBody,
                excerpt: resolvedExcerpt,
                imageURLs: resolvedImages,
                readCount: resolvedReads,
                likeCount: resolvedLikes,
                locationText: resolvedLocation,
                hashtag: resolvedHashtag,
                comments: resolvedComments
            ))
        }
    }

    // MARK: - 正文与评论 JSON 公共解析器

    private struct ParsedArticleContent {
        let fullBody: String
        let excerpt: String
        let imageURLs: [String]
        let readCount: Int
        let likeCount: Int
        let locationText: String?
        let hashtag: String?
    }

    private static func parseArticleContentJSON(data: Data?, fallbackTitle: String, fundName: String) -> ParsedArticleContent? {
        guard let data,
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let postObj = (root["post"] as? [String: Any]) ?? (root["re"] as? [String: Any])
        else { return nil }

        let rawHtml = (postObj["post_content"] as? String) ?? (postObj["content"] as? String) ?? ""
        let rawAbstract = (postObj["post_abstract"] as? String) ?? ""
        let strippedBody = cleanEastmoneyText(stripHTML(rawHtml))
        let strippedAbstract = cleanEastmoneyText(stripHTML(rawAbstract))

        var imgs: [String] = []
        if let arr = postObj["post_pic_url"] as? [String] {
            imgs.append(contentsOf: arr.filter { !$0.isEmpty })
        }
        if let arr2 = postObj["post_pic_url2"] as? [String] {
            for u in arr2 where !u.isEmpty && !imgs.contains(u) { imgs.append(u) }
        }
        for u in extractImageURLs(fromHTML: rawHtml) where !imgs.contains(u) {
            imgs.append(u)
        }

        let reads = (postObj["post_click_count"] as? Int) ?? Int("\(postObj["post_click_count"] ?? "")") ?? 0
        let likes = (postObj["post_like_count"] as? Int) ?? Int("\(postObj["post_like_count"] ?? "")") ?? 0
        let locRaw = (postObj["post_ip_address"] as? String) ?? (postObj["ip_address"] as? String) ?? ""
        let loc = locRaw.trimmingCharacters(in: .whitespacesAndNewlines)

        // 提取真实关联话题或正文中的 #话题#
        var topicTag: String?
        if let rt = postObj["relate_topic"] as? [String: Any],
           let tName = (rt["name"] as? String) ?? (rt["topic_name"] as? String),
           !tName.isEmpty
        {
            topicTag = tName.hasPrefix("#") ? tName : "#\(tName)"
        }
        if topicTag == nil {
            topicTag = extractOrDeriveHashtag(title: fallbackTitle, body: strippedBody, fundName: fundName)
        }

        let finalBody = strippedBody.isEmpty ? strippedAbstract : strippedBody
        let finalExcerpt = strippedAbstract.isEmpty ? strippedBody : strippedAbstract

        return ParsedArticleContent(
            fullBody: finalBody,
            excerpt: finalExcerpt,
            imageURLs: imgs,
            readCount: reads,
            likeCount: likes,
            locationText: loc.isEmpty ? nil : loc,
            hashtag: topicTag
        )
    }

    private static func parseReplyListJSON(data: Data?, postAuthorName: String) -> [FundDiscussionComment] {
        guard let data,
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let list = root["re"] as? [[String: Any]]
        else { return [] }

        var comments: [FundDiscussionComment] = []
        for item in list {
            let rid = "\(item["reply_id"] ?? UUID().uuidString)"
            let userObj = item["reply_user"] as? [String: Any]
            let uName = (userObj?["user_nickname"] as? String)
                ?? (item["user_nickname"] as? String)
                ?? "热心基友"
            let rawUid = (userObj?["user_id"] as? String)
                ?? (item["user_id"] as? String)
                ?? "\(userObj?["user_id"] ?? item["user_id"] ?? "")"
            let cleanUid = rawUid.filter(\.isNumber)
            let avatarURL: String? = cleanUid.isEmpty ? nil : "https://avator.eastmoney.com/qface/\(cleanUid)/120"
            let rawText = (item["reply_text"] as? String) ?? ""
            let cleanText = cleanEastmoneyText(stripHTML(rawText))
            guard !cleanText.isEmpty else { continue }
            let timeStr = formatShortTime((item["reply_publish_time"] as? String) ?? (item["reply_time"] as? String) ?? "")
            let loc = ((item["reply_ip_address"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let likes = (item["reply_like_count"] as? Int) ?? Int("\(item["reply_like_count"] ?? "")") ?? 0
            let isAuthor = (item["reply_is_author"] as? Bool) ?? (uName == postAuthorName)
            comments.append(FundDiscussionComment(
                id: rid,
                authorName: uName,
                authorAvatarURL: avatarURL,
                isPostAuthor: isAuthor,
                content: cleanText,
                timeText: timeStr,
                locationText: loc.isEmpty ? nil : loc,
                likeCount: likes
            ))
        }
        return comments
    }

    // MARK: - 解析与兜底

    private func parseEastmoneyList(
        data: Data?,
        fundCode: String,
        fundName: String,
        tab: FundDiscussionTab,
        managerNames: [String]
    ) -> [FundDiscussionPost] {
        guard let data,
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rows = root["re"] as? [[String: Any]]
        else { return [] }

        var posts: [FundDiscussionPost] = []
        let expectedBar = "of\(fundCode)"
        for row in rows {
            let pid = "\(row["post_id"] ?? "")"
            guard !pid.isEmpty else { continue }
            let barCode = (row["stockbar_code"] as? String) ?? ""
            let topStatus = (row["post_top_status"] as? Int) ?? 0
            // 过滤全站推广置顶广告帖（非本基金吧的推广活动）
            if topStatus >= 2 && !barCode.isEmpty && barCode.lowercased() != expectedBar.lowercased() {
                continue
            }

            let title = Self.stripHTML((row["post_title"] as? String) ?? "")
            let abstractRaw = (row["post_abstract"] as? String) ?? (row["post_content"] as? String) ?? ""
            let excerpt = Self.stripHTML(abstractRaw)
            guard !title.isEmpty || !excerpt.isEmpty else { continue }

            let userObj = row["post_user"] as? [String: Any]
            let author = (userObj?["user_nickname"] as? String)
                ?? (row["user_nickname"] as? String)
                ?? "热心基友"
            let rawUid = (userObj?["user_id"] as? String)
                ?? (row["user_id"] as? String)
                ?? "\(userObj?["user_id"] ?? row["user_id"] ?? "")"
            let cleanUid = rawUid.filter(\.isNumber)
            let headPic = (userObj?["user_head_pic"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let avatarURL: String? = (headPic?.isEmpty == false)
                ? headPic
                : (cleanUid.isEmpty ? nil : "https://avator.eastmoney.com/qface/\(cleanUid)/120")

            let reads = (row["post_click_count"] as? Int) ?? Int("\(row["post_click_count"] ?? "")") ?? 0
            let comments = (row["post_comment_count"] as? Int) ?? Int("\(row["post_comment_count"] ?? "")") ?? 0
            let likes = (row["post_like_count"] as? Int)
                ?? Int("\(row["post_like_count"] ?? "")")
                ?? (row["post_forward_count"] as? Int)
                ?? 0
            let pubTime = Self.formatShortTime((row["post_publish_time"] as? String) ?? (row["post_last_time"] as? String) ?? "")
            let isTop = topStatus > 0
            let postType = (row["post_type"] as? Int) ?? 0
            let isBoilerplateNotice = author == "基金资讯" || title.contains("基金合同更新") || title.contains("托管协议更新") || title.contains("招募说明书")
            let isOfficial = postType == 1 || postType == 2 || isBoilerplateNotice || author.contains("基金") || author.contains("财富号") || managerNames.contains(where: { author.contains($0) || title.contains($0) })

            var imgs: [String] = []
            if let picArr = row["post_pic_url"] as? [String] {
                imgs.append(contentsOf: picArr.filter { !$0.isEmpty })
            } else if let picStr = row["post_pic_url"] as? String, !picStr.isEmpty {
                imgs.append(contentsOf: picStr.components(separatedBy: ",").filter { !$0.isEmpty })
            }
            if imgs.isEmpty {
                imgs = Self.extractImageURLs(fromHTML: abstractRaw)
            }

            let tag: String? = isOfficial
                ? (managerNames.contains(where: { author.contains($0) }) ? "现任基金经理" : "基金官方")
                : (comments >= 5 || reads >= 500 ? "热心基友" : nil)

            let derivedHashtag = Self.extractOrDeriveHashtag(title: title, body: excerpt, fundName: fundName)

            posts.append(FundDiscussionPost(
                id: pid,
                title: title.isEmpty ? String(excerpt.prefix(28)) : title,
                excerpt: excerpt.isEmpty ? title : excerpt,
                fullBody: excerpt,
                authorName: author,
                authorTag: tag,
                authorAvatarURL: avatarURL,
                publishTimeText: pubTime,
                locationText: nil,
                readCount: reads,
                commentCount: comments,
                likeCount: likes,
                imageURLs: imgs,
                hashtag: derivedHashtag,
                isPinned: isTop,
                isOfficialOrManager: isOfficial,
                hotReplies: [],
                webURL: "https://mguba.eastmoney.com/mguba/article/0/\(pid)"
            ))
        }

        if tab == .manager {
            let filtered = posts.filter(\.isOfficialOrManager)
            return filtered.isEmpty ? Array(posts.prefix(12)) : filtered
        }
        if tab == .recommended {
            // 推荐 Tab 优先把真实基民讨论（有评论/高阅读）排在前面，官方合同更新类排后
            return posts.sorted { a, b in
                if a.isPinned != b.isPinned { return a.isPinned }
                let aNotice = a.authorName == "基金资讯"
                let bNotice = b.authorName == "基金资讯"
                if aNotice != bNotice { return !aNotice }
                return (a.commentCount * 20 + a.readCount) > (b.commentCount * 20 + b.readCount)
            }
        }
        return posts
    }

    private func fetchFallbackPosts(
        fundCode: String,
        fundName: String,
        tab: FundDiscussionTab,
        managerNames: [String],
        completion: @escaping ([FundDiscussionPost]) -> Void
    ) {
        // 兜底 1：拉取天天基金该基金的官方公告与机构解读（特别适合「基金经理」Tab）
        let urlStr = "https://fundmobapi.eastmoney.com/FundMApi/FundNoticeList.ashx?FCODE=\(fundCode)&pageIndex=1&pageSize=15&deviceid=Wap&plat=Wap&product=EFund&version=2.0.0"
        guard let url = URL(string: urlStr) else {
            DispatchQueue.main.async { completion([]) }
            return
        }
        var req = URLRequest(url: url)
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")
        session.dataTask(with: req) { data, _, _ in
            var result: [FundDiscussionPost] = []
            if let data,
               let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let arr = root["Datas"] as? [[String: Any]]
            {
                let mgrLabel = managerNames.first ?? "\(fundName.prefix(4))基金"
                for item in arr {
                    let nid = "\(item["ID"] ?? UUID().uuidString)"
                    let title = (item["TITLE"] as? String) ?? ""
                    guard !title.isEmpty else { continue }
                    let dateStr = (item["PUBLISHDATE"] as? String) ?? ""
                    let shortDate = dateStr.count >= 10 ? String(dateStr.prefix(10)) : dateStr
                    result.append(FundDiscussionPost(
                        id: nid,
                        title: title,
                        excerpt: "【基金官方公告】\(title)，请投资者结合自身风险偏好与持有周期理性关注。",
                        fullBody: "【基金官方公告】\(title)\n\n发布日期：\(shortDate)\n相关基金：\(fundName)（\(fundCode)）",
                        authorName: tab == .manager ? mgrLabel : "\(fundName.prefix(4))基金官方",
                        authorTag: tab == .manager ? "基金经理 / 官方" : "官方公告",
                        authorAvatarURL: nil,
                        publishTimeText: shortDate,
                        locationText: nil,
                        readCount: 0,
                        commentCount: 0,
                        likeCount: 0,
                        imageURLs: [],
                        hashtag: "#基金公告",
                        isPinned: false,
                        isOfficialOrManager: true,
                        hotReplies: [],
                        webURL: "https://fundf10.eastmoney.com/jjgg_\(fundCode).html"
                    ))
                }
            }
            DispatchQueue.main.async { completion(result) }
        }.resume()
    }

    // MARK: - 文本、话题标签与时间格式化工具

    /// 清理东方财富内嵌的 `$基金名(OTCFUND|000000)$` 标记为可读文本
    private static func cleanEastmoneyText(_ raw: String) -> String {
        guard !raw.isEmpty else { return "" }
        let pattern = #"\$([^$\(]+)\([^)]+\)\$"#
        var out = raw
        if let regex = try? NSRegularExpression(pattern: pattern) {
            out = regex.stringByReplacingMatches(
                in: out,
                range: NSRange(location: 0, length: (out as NSString).length),
                withTemplate: "$1"
            )
        }
        return out
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\n{3,}", with: "\n\n", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// 优先提取正文/标题中的 `#话题#`，否则按基金类型与帖子关键词推导简洁话题标签
    private static func extractOrDeriveHashtag(title: String, body: String, fundName: String) -> String {
        let combined = "\(title) \(body)"
        if let regex = try? NSRegularExpression(pattern: #"#([^#\n]{2,14})#"#),
           let m = regex.firstMatch(in: combined, range: NSRange(location: 0, length: (combined as NSString).length)),
           m.numberOfRanges >= 2
        {
            let tag = (combined as NSString).substring(with: m.range(at: 1)).trimmingCharacters(in: .whitespacesAndNewlines)
            if !tag.isEmpty { return "#\(tag)" }
        }

        let probe = "\(title) \(fundName)"
        if probe.contains("利率债") || probe.contains("国债") || probe.contains("超长") { return "#利率债" }
        if probe.contains("信用债") || probe.contains("短债") { return "#信用债" }
        if probe.contains("债市") || probe.contains("债券") || probe.contains("纯债") || probe.contains("收蛋") { return "#每日债市观察" }
        if probe.contains("纳斯达克") || probe.contains("纳指") { return "#纳斯达克" }
        if probe.contains("标普") { return "#标普500" }
        if probe.contains("QDII") || probe.contains("海外") || probe.contains("美股") { return "#QDII海外" }
        if probe.contains("黄金") || probe.contains("贵金属") { return "#黄金投资" }
        if probe.contains("红利") || probe.contains("高股息") { return "#红利低波" }
        if probe.contains("科技") || probe.contains("AI") || probe.contains("半导体") || probe.contains("芯片") { return "#科技成长" }
        if probe.contains("操作") || probe.contains("加仓") || probe.contains("上车") || probe.contains("布局") { return "#每日操作分享" }
        if probe.contains("公告") || probe.contains("合同") || probe.contains("报告") { return "#基金公告" }
        return "#基金讨论"
    }

    private static func stripHTML(_ html: String) -> String {
        guard !html.isEmpty else { return "" }
        var text = html
            .replacingOccurrences(of: "<br\\s*/?>", with: "\n", options: .regularExpression)
            .replacingOccurrences(of: "</p>", with: "\n", options: .caseInsensitive)
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        let entities: [(String, String)] = [
            ("&nbsp;", " "), ("&amp;", "&"), ("&lt;", "<"), ("&gt;", ">"),
            ("&quot;", "\""), ("&#39;", "'"), ("&ldquo;", "“"), ("&rdquo;", "”"),
        ]
        for (k, v) in entities {
            text = text.replacingOccurrences(of: k, with: v)
        }
        return text
            .replacingOccurrences(of: "\n{3,}", with: "\n\n", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func extractImageURLs(fromHTML html: String) -> [String] {
        guard !html.isEmpty else { return [] }
        let pattern = #"https?://[^\s"'<>]+?\.(?:jpg|jpeg|png|webp|gif)"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return [] }
        let ns = html as NSString
        let matches = regex.matches(in: html, range: NSRange(location: 0, length: ns.length))
        var urls: [String] = []
        for m in matches {
            let u = ns.substring(with: m.range)
            if !u.contains("face"), !u.contains("emoji"), !urls.contains(u) {
                urls.append(u)
            }
        }
        return urls
    }

    private static func formatShortTime(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "刚刚" }
        let df = DateFormatter()
        df.timeZone = TimeZone(identifier: "Asia/Shanghai")
        df.dateFormat = "yyyy-MM-dd HH:mm:ss"
        guard let dt = df.date(from: trimmed) else {
            return trimmed.count >= 16 ? String(trimmed.dropFirst(5).prefix(11)) : trimmed
        }
        let sec = Int(Date().timeIntervalSince(dt))
        if sec < 60 { return "\(max(1, sec))秒前" }
        if sec < 3600 { return "\(sec / 60)分钟前" }
        if sec < 86400 { return "\(sec / 3600)小时前" }
        let out = DateFormatter()
        out.dateFormat = "MM-dd HH:mm"
        return out.string(from: dt)
    }
}
