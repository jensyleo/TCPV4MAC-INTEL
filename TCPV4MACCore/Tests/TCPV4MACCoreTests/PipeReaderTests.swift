//
//  PipeReaderTests.swift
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

final class PipeReaderTests: XCTestCase {
    /// Regression test for the lsof pipe deadlock: the child fills the stderr
    /// pipe (far beyond its ~64 KB buffer) *before* writing to stdout. Reading
    /// stdout to EOF first would block forever; concurrent readers must not.
    func testBothPipesDrainEvenWhenStderrFillsFirst() throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", "head -c 1000000 /dev/zero >&2; echo done"]
        let out = Pipe(), err = Pipe()
        process.standardOutput = out
        process.standardError = err
        try process.run()

        let outReader = PipeReader(out.fileHandleForReading)
        let errReader = PipeReader(err.fileHandleForReading)
        let outData = outReader.finish()
        let errData = errReader.finish()
        process.waitUntilExit()

        XCTAssertEqual(String(decoding: outData, as: UTF8.self), "done\n")
        XCTAssertEqual(errData.count, 1_000_000)
    }
}
