//
//  DictionaryPruningTests.swift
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

final class DictionaryPruningTests: XCTestCase {
    func testKeepsOnlyLiveKeys() {
        let cache = [100: "com.apple.Safari", 200: "com.example.old", 300: "com.example.keep"]
        XCTAssertEqual(cache.pruned(keeping: [100, 300]), [100: "com.apple.Safari", 300: "com.example.keep"])
    }

    func testRecycledPidDoesNotInheritStaleValue() {
        var bundleByPID = [4242: "com.example.first"]
        bundleByPID = bundleByPID.pruned(keeping: [])          // first process exited
        XCTAssertNil(bundleByPID[4242])                        // pid reused → must look up again
    }

    func testEmptyLiveSetClearsEverything() {
        XCTAssertTrue(["a": 1].pruned(keeping: []).isEmpty)
    }

    func testUnknownLiveKeysAreIgnored() {
        XCTAssertEqual(["a": 1].pruned(keeping: ["a", "zzz"]), ["a": 1])
    }
}
