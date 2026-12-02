//
//  IDOrderTests.swift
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

final class IDOrderTests: XCTestCase {
    func testNoSavedOrderKeepsDeclaredOrder() {
        XCTAssertEqual(IDOrder.merged(current: ["a", "b", "c"], saved: nil), ["a", "b", "c"])
    }

    func testSavedOrderWins() {
        XCTAssertEqual(IDOrder.merged(current: ["a", "b", "c"], saved: ["c", "a", "b"]), ["c", "a", "b"])
    }

    func testNewIdsAreAppendedInDeclaredOrder() {
        XCTAssertEqual(IDOrder.merged(current: ["a", "b", "x", "y"], saved: ["b", "a"]), ["b", "a", "x", "y"])
    }

    func testRemovedIdsAreDropped() {
        XCTAssertEqual(IDOrder.merged(current: ["a", "c"], saved: ["c", "gone", "a"]), ["c", "a"])
    }

    func testDuplicatesInSavedAreCollapsed() {
        XCTAssertEqual(IDOrder.merged(current: ["a", "b"], saved: ["b", "b", "a", "a"]), ["b", "a"])
    }

    func testEmptySavedFallsBackToAllCurrent() {
        XCTAssertEqual(IDOrder.merged(current: ["a", "b"], saved: []), ["a", "b"])
    }
}
