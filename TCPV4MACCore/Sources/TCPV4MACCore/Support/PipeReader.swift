//
//  PipeReader.swift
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

/// Drains a pipe to EOF on a background queue, so two pipes (stdout and
/// stderr) can be read concurrently — reading them one after the other can
/// deadlock once the second pipe's buffer fills while the first is still open.
final class PipeReader: @unchecked Sendable {
    private let lock = NSLock()
    private let done = DispatchGroup()
    private var data = Data()

    init(_ handle: FileHandle) {
        done.enter()
        DispatchQueue.global(qos: .userInitiated).async { [self] in
            let bytes = handle.readDataToEndOfFile()
            lock.lock()
            data = bytes
            lock.unlock()
            done.leave()
        }
    }

    /// Blocks until the pipe reaches EOF, then returns everything read.
    func finish() -> Data {
        done.wait()
        lock.lock()
        defer { lock.unlock() }
        return data
    }
}
