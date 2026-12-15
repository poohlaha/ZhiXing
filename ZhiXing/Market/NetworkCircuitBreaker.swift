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
/// 某个域名出现超时 / 连不上后，在冷却期内直接走降级数据，不再反复发请求刷屏控制台、占用连接。
final class NetworkCircuitBreaker {
    static let shared = NetworkCircuitBreaker()

    /// 熔断冷却时长（秒），到期后自动放行一次请求重新探测
    private let cooldown: TimeInterval = 180
    private var blockedUntil: [String: Date] = [:]
    private let lock = NSLock()

    private init() {}

    /// 仅对易超时的东方财富实时推送域名（push2.eastmoney.com）启用熔断，push2his 历史接口与腾讯/财联社不受影响
    func isGuarded(host: String?) -> Bool {
        guard let host else { return false }
        return host == "push2.eastmoney.com" || host.hasSuffix(".push2.eastmoney.com")
    }

    func isOpen(host: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard let until = blockedUntil[host] else { return false }
        if until > Date() { return true }
        blockedUntil[host] = nil
        return false
    }

    func record(host: String, error: Error?) {
        guard let urlError = error as? URLError else {
            if error == nil {
                lock.lock()
                blockedUntil[host] = nil
                lock.unlock()
            }
            return
        }
        switch urlError.code {
        case .timedOut, .cannotConnectToHost, .cannotFindHost, .networkConnectionLost,
             .secureConnectionFailed, .dnsLookupFailed, .notConnectedToInternet:
            lock.lock()
            blockedUntil[host] = Date().addingTimeInterval(cooldown)
            lock.unlock()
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
        if breaker.isOpen(host: host) {
            return ZXSkippedTask {
                DispatchQueue.global(qos: .utility).async {
                    completionHandler(nil, nil, URLError(.timedOut))
                }
            }
        }
        return dataTask(with: request) { data, response, error in
            breaker.record(host: host, error: error)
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
