//
//  CSV.swift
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

/// CSV helpers shared by every export path (file export, clipboard copy, event log).
public enum CSV {
    /// Escapes one field. A process or user name is attacker-influenceable (any
    /// process can set its own name) and a CSV is meant to be opened in
    /// Excel/Numbers — a value starting with `=`, `+`, `-`, `@`, tab, or CR would
    /// otherwise be interpreted as a formula there (CWE-1236). Prefixing with `'`
    /// neutralizes that while staying valid, readable CSV.
    public static func escape(_ field: String) -> String {
        var s = field
        if let first = s.unicodeScalars.first, "=+-@\t\r".unicodeScalars.contains(first) {
            s = "'" + s
        }
        guard s.contains(",") || s.contains("\"") || s.contains("\n") || s.contains("\r") else { return s }
        return "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    public static func row(_ fields: [String]) -> String {
        fields.map(escape).joined(separator: ",")
    }
}
