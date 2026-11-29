//
//  NetworkManager.swift
//  NSCoreNetwork
//
//  Created by apple on 27/11/26.
//

import Foundation

public protocol MemoryCaching: Sendable {

    func value(forKey key: String) -> Data?

    func setValue(
        _ value: Data,
        forKey key: String
    )

    func removeValue(forKey key: String)
}

private final class MemoryCacheEntry: NSObject {

    let data: NSData
    let expirationDate: Date

    init(data: Data, ttl: TimeInterval) {
        self.data = data as NSData
        self.expirationDate = Date().addingTimeInterval(ttl)
    }

    var isExpired: Bool {
        Date() >= expirationDate
    }
}

public final class MemoryCache: MemoryCaching, @unchecked Sendable {

    private let cache = NSCache<NSString, MemoryCacheEntry>()
    private let ttl: TimeInterval

    public init(
        ttl: TimeInterval = 300,
        countLimit: Int = 100,
        totalCostLimit: Int = 0
    ) {
        self.ttl = max(0, ttl)
        cache.countLimit = countLimit
        cache.totalCostLimit = totalCostLimit
    }

    public func value(forKey key: String) -> Data? {

        let cacheKey = key as NSString
        guard let entry = cache.object(forKey: cacheKey) else {
            return nil
        }

        guard !entry.isExpired else {
            cache.removeObject(forKey: cacheKey)
            return nil
        }

        return entry.data as Data
    }

    public func setValue(
        _ value: Data,
        forKey key: String
    ) {
        guard ttl > 0 else {
            return
        }

        let entry = MemoryCacheEntry(
            data: value,
            ttl: ttl
        )

        cache.setObject(
            entry,
            forKey: key as NSString,
            cost: value.count
        )
    }

    public func removeValue(forKey key: String) {
        cache.removeObject(forKey: key as NSString)
    }

    public func removeAll() {
        cache.removeAllObjects()
    }
}
