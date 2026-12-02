//
//  ConnectionEventLogTests.swift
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

final class ConnectionEventLogTests: XCTestCase {
    private func event(_ kind: ConnectionChangeKind, pid: Int = 1, previous: Connection? = nil) -> ConnectionEvent {
        ConnectionEvent(kind: kind, connection: makeConn(pid: pid), previous: previous)
    }

    func testRecordsInOrderWithMonotonicIDs() {
        var log = ConnectionEventLog(capacity: 10)
        log.record([event(.added, pid: 1), event(.removed, pid: 2)], at: Date(timeIntervalSince1970: 10))
        log.record([event(.modified, pid: 3)], at: Date(timeIntervalSince1970: 20))
        XCTAssertEqual(log.events.map(\.id), [1, 2, 3])
        XCTAssertEqual(log.events.map(\.kind), [.added, .removed, .modified])
        XCTAssertEqual(log.events[2].date, Date(timeIntervalSince1970: 20))
    }

    func testCapacityEvictsOldestFirst() {
        var log = ConnectionEventLog(capacity: 3)
        log.record((1...5).map { event(.added, pid: $0) })
        XCTAssertEqual(log.count, 3)
        XCTAssertEqual(log.events.map(\.connection.pid), [3, 4, 5])
    }

    func testIDsAreNeverReusedAfterEviction() {
        var log = ConnectionEventLog(capacity: 2)
        log.record((1...4).map { event(.added, pid: $0) })
        log.record([event(.added, pid: 9)])
        XCTAssertEqual(log.events.map(\.id), [4, 5])
    }

    func testModifiedKeepsPreviousState() {
        var log = ConnectionEventLog()
        let before = makeConn(pid: 1, state: .synSent)
        log.record([ConnectionEvent(kind: .modified, connection: makeConn(pid: 1, state: .established), previous: before)])
        XCTAssertEqual(log.events.first?.previousState, .synSent)
        XCTAssertEqual(log.events.first?.connection.state, .established)
    }

    func testRemoveAllEmptiesButKeepsCounting() {
        var log = ConnectionEventLog()
        log.record([event(.added), event(.added)])
        log.removeAll()
        XCTAssertEqual(log.count, 0)
        log.record([event(.removed)])
        XCTAssertEqual(log.events.first?.id, 3)
    }

    func testMinimumCapacityIsOne() {
        var log = ConnectionEventLog(capacity: 0)
        log.record([event(.added, pid: 1), event(.added, pid: 2)])
        XCTAssertEqual(log.count, 1)
        XCTAssertEqual(log.events.first?.connection.pid, 2)
    }
}
