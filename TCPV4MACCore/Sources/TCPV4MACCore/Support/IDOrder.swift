//
//  IDOrder.swift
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

/// Reconciles a user-saved ordering of identifiers with the identifiers that
/// currently exist (used for the customizable toolbar).
public enum IDOrder {
    /// The saved order, with ids it doesn't mention (new items added since the
    /// user last reordered) appended at the end in their declared order, and ids
    /// that no longer exist dropped. Duplicates in `saved` are collapsed.
    public static func merged(current: [String], saved: [String]?) -> [String] {
        guard let saved else { return current }
        let currentSet = Set(current)
        var seen = Set<String>()
        let kept = saved.filter { currentSet.contains($0) && seen.insert($0).inserted }
        let newOnes = current.filter { !seen.contains($0) }
        return kept + newOnes
    }
}
