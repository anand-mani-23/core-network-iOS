//
//  NetworkManager.swift
//  NSCoreNetwork
//
//  Created by apple on 27/11/26.
//

import Foundation

// MARK: - Protocol
public protocol MemoryCaching: Sendable {
    func value<T>(forKey key: String) -> T?
    func setValue<T>(_ value: T, forKey key: String)
    func setValue<T>(_ value: T, forKey key: String, ttl: TimeInterval?)

    func removeValue(forKey key: String)
    func removeAll()
}

// MARK: - Entry that holds Any type + expiry
private final class MemoryCacheEntry: NSObject {
    let value: Any
    let expirationDate: Date
    
    init(value: Any, ttl: TimeInterval) {
        self.value = value
        self.expirationDate = Date().addingTimeInterval(ttl)
    }
    
    var isExpired: Bool {
        Date() >= expirationDate
    }
}

// MARK: - Thread-safe Sendable Cache
public final class MemoryCache: MemoryCaching, @unchecked Sendable {

    private let cache = NSCache<NSString, MemoryCacheEntry>()
    private let defaultTTL: TimeInterval
    private let lock = NSLock()

    public init(
        ttl: TimeInterval = 300,
        countLimit: Int = 100,
        totalCostLimit: Int = 0
    ) {
        self.defaultTTL = max(0, ttl)
        cache.countLimit = countLimit
        cache.totalCostLimit = totalCostLimit
    }

    // MARK: Generic SET
    public func setValue<T>(_ value: T, forKey key: String) {
        setValue(value, forKey: key, ttl: nil)
    }

    public func setValue<T>(_ value: T, forKey key: String, ttl: TimeInterval?) {
        let effectiveTTL = ttl ?? defaultTTL
        guard effectiveTTL > 0 else { return }

        let entry = MemoryCacheEntry(value: value, ttl: effectiveTTL)

        let cost: Int
        if let data = value as? Data {
            cost = data.count
        } else if let nsData = value as? NSData {
            cost = nsData.length
        } else {
            cost = 1
        }
        
        cache.setObject(entry, forKey: key as NSString, cost: cost)
    }

    // MARK: Generic GET
    public func value<T>(forKey key: String) -> T? {
        let nsKey = key as NSString
        guard let entry = cache.object(forKey: nsKey) else { return nil }
        
        guard !entry.isExpired else {
            lock.lock()
            cache.removeObject(forKey: nsKey)
            lock.unlock()
            return nil
        }
        
        if let typed = entry.value as? T {
            return typed
        }
        
        return nil
    }

    // MARK: Remove
    public func removeValue(forKey key: String) {
        cache.removeObject(forKey: key as NSString)
    }

    public func removeAll() {
        cache.removeAllObjects()
    }
}

// MARK: - Optional Sugar for Codable auto-decode if you saved Data
public extension MemoryCaching {
    func decodedValue<T: Decodable>(forKey key: String, as type: T.Type) -> T? {
        guard let data: Data = value(forKey: key) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }
    
    func setCodable<T: Encodable>(_ value: T, forKey key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        setValue(data, forKey: key)
    }
}
