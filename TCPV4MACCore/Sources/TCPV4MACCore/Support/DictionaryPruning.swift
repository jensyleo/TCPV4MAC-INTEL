//
//  DictionaryPruning.swift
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

extension Dictionary {
    /// A copy keeping only the entries whose key is in `live`. Used to drop
    /// per-pid / per-path cache entries once the process or file is gone, so a
    /// recycled pid can never inherit a previous process's cached value.
    public func pruned(keeping live: Set<Key>) -> [Key: Value] {
        filter { live.contains($0.key) }
    }
}
