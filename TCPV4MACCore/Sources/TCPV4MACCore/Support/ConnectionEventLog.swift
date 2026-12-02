//
//  ConnectionEventLog.swift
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

/// One entry of the in-memory connection event log.
public struct LoggedEvent: Identifiable, Sendable, Hashable {
    /// Monotonic, unique for the lifetime of the log (never reused after eviction).
    public let id: UInt64
    public let date: Date
    public let kind: ConnectionChangeKind
    public let connection: Connection
    /// For `.modified`: the previous state, e.g. to show "SYN_SENT → ESTABLISHED".
    public let previousState: TCPState?

    public init(id: UInt64, date: Date, kind: ConnectionChangeKind, connection: Connection, previousState: TCPState?) {
        self.id = id
        self.date = date
        self.kind = kind
        self.connection = connection
        self.previousState = previousState
    }
}

/// Bounded, in-memory history of connection changes (added / removed /
/// modified). Nothing is persisted: the log lives and dies with the process.
public struct ConnectionEventLog: Sendable {
    public let capacity: Int
    /// Oldest first.
    public private(set) var events: [LoggedEvent] = []
    private var nextID: UInt64 = 1

    public init(capacity: Int = 5000) {
        self.capacity = max(1, capacity)
    }

    public var count: Int { events.count }

    /// Appends every event of a diff, then evicts the oldest entries beyond `capacity`.
    public mutating func record(_ diffEvents: [ConnectionEvent], at date: Date = Date()) {
        for event in diffEvents {
            events.append(LoggedEvent(
                id: nextID, date: date, kind: event.kind,
                connection: event.connection, previousState: event.previous?.state))
            nextID += 1
        }
        if events.count > capacity {
            events.removeFirst(events.count - capacity)
        }
    }

    public mutating func removeAll() {
        events.removeAll()
    }
}
