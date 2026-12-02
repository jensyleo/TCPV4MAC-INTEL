//
//  CSVTests.swift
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

final class CSVTests: XCTestCase {
    func testPlainFieldIsUnchanged() {
        XCTAssertEqual(CSV.escape("Safari"), "Safari")
        XCTAssertEqual(CSV.escape(""), "")
    }

    func testFormulaLeadersArePrefixed() {
        for leader in ["=", "+", "-", "@", "\t", "\r"] {
            let escaped = CSV.escape("\(leader)SUM(A1)")
            XCTAssertTrue(escaped.hasPrefix("'") || escaped.hasPrefix("\"'"),
                          "leader \(leader.debugDescription) was not neutralized: \(escaped)")
        }
        XCTAssertEqual(CSV.escape("=cmd|' /C calc'!A0"), "'=cmd|' /C calc'!A0")
        XCTAssertEqual(CSV.escape("@SUM(1+1)"), "'@SUM(1+1)")
    }

    func testFormulaCharacterInTheMiddleIsLeftAlone() {
        XCTAssertEqual(CSV.escape("a=b"), "a=b")
        XCTAssertEqual(CSV.escape("1.2.3.4-x"), "1.2.3.4-x")
    }

    func testQuotingForSeparatorsQuotesAndNewlines() {
        XCTAssertEqual(CSV.escape("a,b"), "\"a,b\"")
        XCTAssertEqual(CSV.escape("say \"hi\""), "\"say \"\"hi\"\"\"")
        XCTAssertEqual(CSV.escape("line1\nline2"), "\"line1\nline2\"")
    }

    func testFormulaLeaderAndQuotingCombine() {
        XCTAssertEqual(CSV.escape("=a,b"), "\"'=a,b\"")
    }

    func testRowJoinsEscapedFields() {
        XCTAssertEqual(CSV.row(["pid", "=evil", "a,b"]), "pid,'=evil,\"a,b\"")
    }
}
