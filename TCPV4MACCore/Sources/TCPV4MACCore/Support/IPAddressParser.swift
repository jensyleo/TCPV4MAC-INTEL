//
//  IPAddressParser.swift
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

/// Strict IP-literal validation. Anything that reaches a subprocess argument
/// (whois) or a resolver call must pass through here first, so a crafted string
/// can never be interpreted as an option or a hostname.
public enum IPAddressParser {
    public struct Parsed: Sendable, Equatable {
        /// Canonical text without brackets or zone id.
        public let address: String
        public let isIPv6: Bool

        /// True for addresses that only make sense on the local machine or
        /// network: loopback, private (RFC 1918 / ULA), link-local, multicast,
        /// broadcast, unspecified. Looking these up would go to the local
        /// network (mDNS), which macOS gates behind a "Local Network" prompt.
        public var isLocalNetwork: Bool {
            if isIPv6 {
                var raw = in6_addr()
                guard inet_pton(AF_INET6, address, &raw) == 1 else { return true }
                let b = withUnsafeBytes(of: &raw) { Array($0) }
                if b.allSatisfy({ $0 == 0 }) { return true }                         // ::
                if b[0..<15].allSatisfy({ $0 == 0 }) && b[15] == 1 { return true }   // ::1
                if b[0] == 0xfe && (b[1] & 0xc0) == 0x80 { return true }             // fe80::/10
                if (b[0] & 0xfe) == 0xfc { return true }                             // fc00::/7
                if b[0] == 0xff { return true }                                      // ff00::/8
                if b[0..<10].allSatisfy({ $0 == 0 }) && b[10] == 0xff && b[11] == 0xff {
                    return Self.isLocalIPv4([b[12], b[13], b[14], b[15]])            // ::ffff:a.b.c.d
                }
                return false
            }
            var raw = in_addr()
            guard inet_pton(AF_INET, address, &raw) == 1 else { return true }
            return Self.isLocalIPv4(withUnsafeBytes(of: &raw) { Array($0) })
        }

        private static func isLocalIPv4(_ b: [UInt8]) -> Bool {
            switch (b[0], b[1]) {
            case (0, _), (10, _), (127, _): return true
            case (169, 254): return true
            case (172, 16...31): return true
            case (192, 168): return true
            case (224...255, _): return true                                         // multicast, reserved, broadcast
            default: return false
            }
        }
    }

    /// Accepts `1.2.3.4`, `::1`, `[::1]`, `fe80::1%en0` (zone id is dropped).
    /// Rejects hostnames, empty strings, whitespace, option-like input and
    /// anything `inet_pton` doesn't accept.
    public static func parse(_ text: String) -> Parsed? {
        var s = text
        if s.hasPrefix("["), s.hasSuffix("]") { s = String(s.dropFirst().dropLast()) }
        if let zone = s.firstIndex(of: "%") { s = String(s[..<zone]) }
        guard !s.isEmpty, s.count <= 45 else { return nil }
        guard s.allSatisfy({ $0.isHexDigit || $0 == "." || $0 == ":" }) else { return nil }

        var v4 = in_addr()
        if inet_pton(AF_INET, s, &v4) == 1 { return Parsed(address: s, isIPv6: false) }
        var v6 = in6_addr()
        if inet_pton(AF_INET6, s, &v6) == 1 { return Parsed(address: s, isIPv6: true) }
        return nil
    }
}
