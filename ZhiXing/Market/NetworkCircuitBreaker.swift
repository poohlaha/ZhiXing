//
//  NetworkCircuitBreaker.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/14.
//

import Foundation

/// 可被 `.resume()` 启动的请求任务（真实 URLSessionDataTask 或被熔断跳过的占位任务）
protocol ZXResumableTask {
    func resume()
}

extension URLSessionDataTask: ZXResumableTask {}

/// 熔断期间直接回调失败的占位任务，不发起任何网络请求
private struct ZXSkippedTask: ZXResumableTask {
    let fire: () -> Void
    func resume() {
        fire()
    }
}

/// 不稳定数据源（东方财富 push2 / push2his 等）熔断器：
/// 某个域名出现超时 / 5xx / 连不上后，在冷却期内直接走降级数据，不再反复发请求刷屏控制台、占用连接。
final class NetworkCircuitBreaker {
    static let shared = NetworkCircuitBreaker()

    /// 熔断冷却时长（秒），到期后仅放行单次探测请求，避免并发洪峰把连接池打爆
    private let cooldown: TimeInterval = 300
    private var blockedUntil: [String: Date] = [:]
    private var probingHosts: Set<String> = []
    private let lock = NSLock()

    private init() {}

    /// 对易超时或返回 502 的东方财富 push2 / push2his 域名统一启用熔断
    func isGuarded(host: String?) -> Bool {
        guard let host = host?.lowercased() else { return false }
        return host == "push2.eastmoney.com"
            || host.hasSuffix(".push2.eastmoney.com")
            || host == "push2his.eastmoney.com"
            || host.hasSuffix(".push2his.eastmoney.com")
    }

    func shouldSkip(host: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if let until = blockedUntil[host] {
            if until > Date() {
                return true
            }
            // 冷却结束：半开态仅允许 1 个探测请求通过，其余并发请求直接降级
            if probingHosts.contains(host) {
                return true
            }
            blockedUntil[host] = nil
            probingHosts.insert(host)
            return false
        }
        return false
    }

    func record(host: String, response: URLResponse?, error: Error?) {
        lock.lock()
        defer { lock.unlock() }
        probingHosts.remove(host)

        if let http = response as? HTTPURLResponse, http.statusCode >= 500 {
            blockedUntil[host] = Date().addingTimeInterval(cooldown)
            return
        }
        guard let urlError = error as? URLError else {
            if error == nil {
                blockedUntil[host] = nil
            }
            return
        }
        switch urlError.code {
        case .timedOut, .cannotConnectToHost, .cannotFindHost, .networkConnectionLost,
             .secureConnectionFailed, .dnsLookupFailed, .notConnectedToInternet:
            blockedUntil[host] = Date().addingTimeInterval(cooldown)
        default:
            break
        }
    }
}

extension URLSession {
    /// 带熔断保护的 dataTask：东方财富域名熔断期间立即以 `URLError(.timedOut)` 回调，调用方自动走降级逻辑
    func zxDataTask(
        with request: URLRequest,
        completionHandler: @escaping (Data?, URLResponse?, Error?) -> Void
    ) -> ZXResumableTask {
        let breaker = NetworkCircuitBreaker.shared
        guard let host = request.url?.host, breaker.isGuarded(host: host) else {
            return dataTask(with: request, completionHandler: completionHandler)
        }
        if breaker.shouldSkip(host: host) {
            return ZXSkippedTask {
                DispatchQueue.global(qos: .utility).async {
                    completionHandler(nil, nil, URLError(.timedOut))
                }
            }
        }
        return dataTask(with: request) { data, response, error in
            breaker.record(host: host, response: response, error: error)
            completionHandler(data, response, error)
        }
    }

    func zxDataTask(
        with url: URL,
        completionHandler: @escaping (Data?, URLResponse?, Error?) -> Void
    ) -> ZXResumableTask {
        zxDataTask(with: URLRequest(url: url, cachePolicy: .useProtocolCachePolicy, timeoutInterval: timeoutIntervalForRequestDefault), completionHandler: completionHandler)
    }

    private var timeoutIntervalForRequestDefault: TimeInterval {
        configuration.timeoutIntervalForRequest
    }
}
