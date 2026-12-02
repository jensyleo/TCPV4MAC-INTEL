//
//  ReverseDNSResolver.swift
//  TCPV4MAC — real-time TCP/UDP connection inspector for macOS
//
//  Copyright (C) 2026 Jensy Leonardo Martínez Cruz
//
//  This program is free software: you can redistribute it and/or modify
//  it under the terms of the GNU General Public License as published by
//  the Free Software Foundation, either version 3 of the License, or
//  (at your option) any later version.
//
//  This program is distributed in the hope that it will be useful,
//  but WITHOUT ANY WARRANTY; without even the implied warranty of
//  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
//  GNU General Public License for more details.
//
//  You should have received a copy of the GNU General Public License
//  along with this program.  If not, see <https://www.gnu.org/licenses/>.
//

import Foundation
#if canImport(Darwin)
import Darwin
#endif

/// Resolves remote IP addresses to hostnames (reverse DNS / PTR) off the main
/// thread, with a bounded cache, negative caching, de-duplication of
/// concurrent lookups for the same address, and a cap on parallel lookups.
public actor ReverseDNSResolver {
    public typealias Lookup = @Sendable (String) -> String?

    private let lookup: Lookup
    private let now: @Sendable () -> Date
    private let positiveTTL: TimeInterval
    private let negativeTTL: TimeInterval
    private let maxEntries: Int
    private let resolveLocalNetwork: Bool
    private let queue: OperationQueue

    private var cache: [String: (name: String?, at: Date)] = [:]
    private var inFlight: [String: Task<String?, Never>] = [:]

    public init(
        positiveTTL: TimeInterval = 3600,
        negativeTTL: TimeInterval = 300,
        maxEntries: Int = 2000,
        maxConcurrent: Int = 8,
        resolveLocalNetwork: Bool = false,
        now: @escaping @Sendable () -> Date = { Date() },
        lookup: @escaping Lookup = ReverseDNSResolver.systemLookup
    ) {
        self.positiveTTL = positiveTTL
        self.negativeTTL = negativeTTL
        self.maxEntries = max(1, maxEntries)
        self.resolveLocalNetwork = resolveLocalNetwork
        self.now = now
        self.lookup = lookup
        let q = OperationQueue()
        q.name = "TCPV4MAC.reverse-dns"
        q.qualityOfService = .utility
        q.maxConcurrentOperationCount = max(1, maxConcurrent)
        self.queue = q
    }

    /// The hostname for `ip`, or `nil` when there is none (or `ip` isn't a
    /// valid IP literal — nothing else is ever handed to the resolver).
    /// Addresses on the local machine or network are never looked up unless
    /// `resolveLocalNetwork` is set: such a lookup goes to the local network
    /// (mDNS), which macOS guards with a "Local Network" permission prompt.
    public func hostname(for ip: String) async -> String? {
        guard let parsed = IPAddressParser.parse(ip) else { return nil }
        if parsed.isLocalNetwork && !resolveLocalNetwork { return nil }
        let key = parsed.address

        if let entry = cache[key] {
            let ttl = entry.name == nil ? negativeTTL : positiveTTL
            if now().timeIntervalSince(entry.at) < ttl { return entry.name }
        }
        if let running = inFlight[key] { return await running.value }

        let lookup = self.lookup
        let queue = self.queue
        let task = Task<String?, Never> {
            await withCheckedContinuation { continuation in
                queue.addOperation { continuation.resume(returning: lookup(key)) }
            }
        }
        inFlight[key] = task
        let name = await task.value
        inFlight[key] = nil
        cache[key] = (name, now())
        evictIfNeeded()
        return name
    }

    /// The cached hostname without triggering a lookup.
    public func cachedHostname(for ip: String) -> String? {
        guard let key = IPAddressParser.parse(ip)?.address else { return nil }
        return cache[key]?.name
    }

    public var cachedCount: Int { cache.count }

    public func removeAll() {
        cache.removeAll()
    }

    private func evictIfNeeded() {
        guard cache.count > maxEntries else { return }
        let overflow = cache.count - maxEntries + maxEntries / 4
        for key in cache.sorted(by: { $0.value.at < $1.value.at }).prefix(overflow).map(\.key) {
            cache[key] = nil
        }
    }

    /// `getnameinfo` with `NI_NAMEREQD`: a numeric fallback is a "no result".
    public static let systemLookup: Lookup = { ip in
        guard let parsed = IPAddressParser.parse(ip) else { return nil }
        var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
        let status: Int32
        if parsed.isIPv6 {
            var addr = sockaddr_in6()
            addr.sin6_len = UInt8(MemoryLayout<sockaddr_in6>.size)
            addr.sin6_family = sa_family_t(AF_INET6)
            guard inet_pton(AF_INET6, parsed.address, &addr.sin6_addr) == 1 else { return nil }
            status = withUnsafePointer(to: &addr) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    getnameinfo($0, socklen_t(MemoryLayout<sockaddr_in6>.size),
                                &host, socklen_t(host.count), nil, 0, NI_NAMEREQD)
                }
            }
        } else {
            var addr = sockaddr_in()
            addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
            addr.sin_family = sa_family_t(AF_INET)
            guard inet_pton(AF_INET, parsed.address, &addr.sin_addr) == 1 else { return nil }
            status = withUnsafePointer(to: &addr) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    getnameinfo($0, socklen_t(MemoryLayout<sockaddr_in>.size),
                                &host, socklen_t(host.count), nil, 0, NI_NAMEREQD)
                }
            }
        }
        guard status == 0 else { return nil }
        let name = String(decoding: host.prefix(while: { $0 != 0 }).map { UInt8(bitPattern: $0) }, as: UTF8.self)
        return name.isEmpty ? nil : name
    }
}
