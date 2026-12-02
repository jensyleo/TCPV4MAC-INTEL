//
//  WhoisClientTests.swift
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

final class WhoisClientTests: XCTestCase {
    private var tempDir: URL!

    override func setUpWithError() throws {
        tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("tcpv4mac-whois-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDir)
    }

    private func script(_ body: String) throws -> String {
        let url = tempDir.appendingPathComponent("fake-whois.sh")
        try "#!/bin/sh\n\(body)\n".write(to: url, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        return url.path
    }

    func testArgumentsAreASingleValidatedAddress() {
        XCTAssertEqual(WhoisClient.arguments(for: "8.8.8.8"), ["8.8.8.8"])
        XCTAssertEqual(WhoisClient.arguments(for: "[2001:db8::1]"), ["2001:db8::1"])
        XCTAssertNil(WhoisClient.arguments(for: "-h evil.example"))
        XCTAssertNil(WhoisClient.arguments(for: "example.com"))
    }

    func testInvalidAddressNeverLaunchesAnything() async {
        let client = WhoisClient(launchPath: "/nonexistent/should-not-run")
        do {
            _ = try await client.lookup("--version")
            XCTFail("expected invalidAddress")
        } catch {
            XCTAssertEqual(error as? WhoisError, .invalidAddress)
        }
    }

    func testMissingToolIsReported() async {
        let client = WhoisClient(launchPath: tempDir.appendingPathComponent("nope").path)
        do {
            _ = try await client.lookup("8.8.8.8")
            XCTFail("expected toolNotFound")
        } catch {
            guard case .toolNotFound = error as? WhoisError else { return XCTFail("got \(error)") }
        }
    }

    func testReturnsToolOutputAndPassesOnlyTheAddress() async throws {
        let path = try script(#"echo "args=$# first=$1""#)
        let output = try await WhoisClient(launchPath: path).lookup("203.0.113.7")
        XCTAssertEqual(output.trimmingCharacters(in: .whitespacesAndNewlines), "args=1 first=203.0.113.7")
    }

    func testTimeoutKillsAHangingTool() async throws {
        let path = try script("sleep 30")
        let started = Date()
        do {
            _ = try await WhoisClient(launchPath: path, timeout: 0.4).lookup("8.8.8.8")
            XCTFail("expected timeout")
        } catch {
            XCTAssertEqual(error as? WhoisError, .timedOut)
        }
        XCTAssertLessThan(Date().timeIntervalSince(started), 10)
    }

    func testOutputIsCapped() async throws {
        let path = try script("yes 'x' | head -c 2000000")
        let output = try await WhoisClient(launchPath: path).lookup("8.8.8.8")
        XCTAssertLessThanOrEqual(output.utf8.count, WhoisClient.maxOutputBytes)
        XCTAssertGreaterThan(output.utf8.count, 0)
    }

    func testFailureWithoutOutputIsAnError() async throws {
        let path = try script("exit 3")
        do {
            _ = try await WhoisClient(launchPath: path).lookup("8.8.8.8")
            XCTFail("expected failure")
        } catch {
            guard case .failed = error as? WhoisError else { return XCTFail("got \(error)") }
        }
    }
}
