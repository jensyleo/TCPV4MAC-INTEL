//
//  IPAddressParserTests.swift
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

final class IPAddressParserTests: XCTestCase {
    func testAcceptsIPv4() {
        XCTAssertEqual(IPAddressParser.parse("93.184.216.34"), .init(address: "93.184.216.34", isIPv6: false))
    }

    func testAcceptsIPv6AndBracketedAndZoned() {
        XCTAssertEqual(IPAddressParser.parse("2001:db8::1")?.isIPv6, true)
        XCTAssertEqual(IPAddressParser.parse("[::1]")?.address, "::1")
        XCTAssertEqual(IPAddressParser.parse("fe80::1%en0")?.address, "fe80::1")
    }

    func testRejectsHostnamesAndGarbage() {
        for bad in ["", "example.com", "localhost", "1.2.3", "1.2.3.4.5", "256.1.1.1", "::g", "12345::"] {
            XCTAssertNil(IPAddressParser.parse(bad), "\(bad) should be rejected")
        }
    }

    func testRejectsOptionLikeAndInjectionInput() {
        for bad in ["-h evil.example", "--help", "1.2.3.4; rm -rf /", "1.2.3.4 -h x", "1.2.3.4\n5.6.7.8",
                    "$(id)", "`id`", "1.2.3.4|cat", " 1.2.3.4", "1.2.3.4 "] {
            XCTAssertNil(IPAddressParser.parse(bad), "\(bad.debugDescription) should be rejected")
        }
    }

    func testClassifiesLocalNetworkAddresses() {
        let local = ["10.1.2.3", "172.16.0.1", "172.31.255.255", "192.168.1.1", "127.0.0.1", "169.254.10.10",
                     "0.0.0.0", "224.0.0.251", "255.255.255.255", "::", "::1", "fe80::1", "fe80::1%en0",
                     "fc00::1", "fd12:3456::1", "ff02::fb", "::ffff:192.168.0.5", "[::1]"]
        for ip in local {
            XCTAssertEqual(IPAddressParser.parse(ip)?.isLocalNetwork, true, "\(ip) should be local")
        }
    }

    func testPublicAddressesAreNotLocalNetwork() {
        let publicIPs = ["8.8.8.8", "1.1.1.1", "34.149.66.165", "172.15.0.1", "172.32.0.1", "192.167.1.1", "193.168.1.1",
                         "100.64.0.1", "2001:4860:4860::8888", "2606:4700::1111", "::ffff:8.8.8.8"]
        for ip in publicIPs {
            XCTAssertEqual(IPAddressParser.parse(ip)?.isLocalNetwork, false, "\(ip) should be public")
        }
    }

    func testRejectsOverlongInput() {
        XCTAssertNil(IPAddressParser.parse(String(repeating: "1", count: 200)))
    }
}
