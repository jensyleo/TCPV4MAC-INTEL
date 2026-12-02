//
//  ReverseDNSResolverTests.swift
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

import XCTest
@testable import TCPV4MACCore

final class ReverseDNSResolverTests: XCTestCase {

    private final class Counter: @unchecked Sendable {
        private let lock = NSLock()
        private var counts: [String: Int] = [:]
        func hit(_ key: String) { lock.lock(); counts[key, default: 0] += 1; lock.unlock() }
        func count(_ key: String) -> Int { lock.lock(); defer { lock.unlock() }; return counts[key, default: 0] }
        var total: Int { lock.lock(); defer { lock.unlock() }; return counts.values.reduce(0, +) }
    }

    private final class Clock: @unchecked Sendable {
        private let lock = NSLock()
        private var current = Date(timeIntervalSince1970: 1_000_000)
        var now: Date { lock.lock(); defer { lock.unlock() }; return current }
        func advance(_ seconds: TimeInterval) { lock.lock(); current += seconds; lock.unlock() }
    }

    func testResolvesAndCaches() async {
        let counter = Counter()
        let resolver = ReverseDNSResolver(lookup: { ip in counter.hit(ip); return "host-\(ip)" })
        let first = await resolver.hostname(for: "93.184.216.34")
        let second = await resolver.hostname(for: "93.184.216.34")
        XCTAssertEqual(first, "host-93.184.216.34")
        XCTAssertEqual(second, first)
        XCTAssertEqual(counter.count("93.184.216.34"), 1)
        let cached = await resolver.cachedHostname(for: "93.184.216.34")
        XCTAssertEqual(cached, first)
    }

    func testNegativeResultsAreCachedToo() async {
        let counter = Counter()
        let resolver = ReverseDNSResolver(lookup: { ip in counter.hit(ip); return nil })
        let a = await resolver.hostname(for: "203.0.113.9")
        let b = await resolver.hostname(for: "203.0.113.9")
        XCTAssertNil(a)
        XCTAssertNil(b)
        XCTAssertEqual(counter.count("203.0.113.9"), 1)
    }

    func testConcurrentRequestsForTheSameAddressShareOneLookup() async {
        let counter = Counter()
        let resolver = ReverseDNSResolver(lookup: { ip in
            counter.hit(ip)
            Thread.sleep(forTimeInterval: 0.2)
            return "slow.example"
        })
        async let a = resolver.hostname(for: "198.51.100.1")
        async let b = resolver.hostname(for: "198.51.100.1")
        async let c = resolver.hostname(for: "198.51.100.1")
        let results = await [a, b, c]
        XCTAssertEqual(results, ["slow.example", "slow.example", "slow.example"])
        XCTAssertEqual(counter.count("198.51.100.1"), 1)
    }

    func testPositiveAndNegativeEntriesExpireIndependently() async {
        let counter = Counter()
        let clock = Clock()
        let resolver = ReverseDNSResolver(
            positiveTTL: 100, negativeTTL: 10, now: { clock.now },
            lookup: { ip in counter.hit(ip); return ip == "1.1.1.1" ? "one.one.one.one" : nil })

        _ = await resolver.hostname(for: "1.1.1.1")
        _ = await resolver.hostname(for: "9.9.9.9")
        clock.advance(11)                         // negative expired, positive still fresh
        _ = await resolver.hostname(for: "1.1.1.1")
        _ = await resolver.hostname(for: "9.9.9.9")
        XCTAssertEqual(counter.count("1.1.1.1"), 1)
        XCTAssertEqual(counter.count("9.9.9.9"), 2)

        clock.advance(100)                        // now the positive one expired as well
        _ = await resolver.hostname(for: "1.1.1.1")
        XCTAssertEqual(counter.count("1.1.1.1"), 2)
    }

    func testLocalNetworkAddressesAreNeverLookedUpByDefault() async {
        let counter = Counter()
        let resolver = ReverseDNSResolver(lookup: { ip in counter.hit(ip); return "x" })
        for local in ["192.168.1.10", "10.4.200.149", "127.0.0.1", "169.254.1.1", "fe80::1%en0", "fd00::2", "224.0.0.251"] {
            let result = await resolver.hostname(for: local)
            XCTAssertNil(result, local)
        }
        XCTAssertEqual(counter.total, 0, "a local-network lookup would trigger macOS's Local Network prompt")
        let publicName = await resolver.hostname(for: "8.8.8.8")
        XCTAssertEqual(publicName, "x")
        XCTAssertEqual(counter.count("8.8.8.8"), 1)
    }

    func testLocalNetworkLookupsCanBeEnabledExplicitly() async {
        let resolver = ReverseDNSResolver(resolveLocalNetwork: true, lookup: { _ in "router.lan" })
        let name = await resolver.hostname(for: "192.168.1.1")
        XCTAssertEqual(name, "router.lan")
    }

    func testInvalidInputNeverReachesTheResolver() async {
        let counter = Counter()
        let resolver = ReverseDNSResolver(lookup: { ip in counter.hit(ip); return "x" })
        for bad in ["", "example.com", "-h evil", "1.2.3.4; id", "999.1.1.1"] {
            let result = await resolver.hostname(for: bad)
            XCTAssertNil(result, "\(bad)")
        }
        XCTAssertEqual(counter.total, 0)
    }

    func testBracketedAndZonedAddressesShareTheCacheEntry() async {
        let counter = Counter()
        let resolver = ReverseDNSResolver(lookup: { ip in counter.hit(ip); return "v6.example" })
        _ = await resolver.hostname(for: "2001:db8::1%en0")
        _ = await resolver.hostname(for: "[2001:db8::1]")
        _ = await resolver.hostname(for: "2001:db8::1")
        XCTAssertEqual(counter.count("2001:db8::1"), 1)
    }

    func testCacheIsBounded() async {
        let resolver = ReverseDNSResolver(maxEntries: 20, lookup: { ip in "h-\(ip)" })
        for i in 1...100 { _ = await resolver.hostname(for: "198.51.100.\(i)") }
        let size = await resolver.cachedCount
        XCTAssertLessThanOrEqual(size, 20)
        XCTAssertGreaterThan(size, 0)
    }

    func testSystemLookupRejectsInvalidInputWithoutNetwork() {
        XCTAssertNil(ReverseDNSResolver.systemLookup("not-an-ip"))
        XCTAssertNil(ReverseDNSResolver.systemLookup("-h evil"))
    }
}
