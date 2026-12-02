//
//  WhoisClient.swift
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

public enum WhoisError: Error, Sendable, Equatable, LocalizedError {
    case invalidAddress
    case toolNotFound(String)
    case timedOut
    case failed(String)

    public var errorDescription: String? {
        switch self {
        case .invalidAddress: return "Not a valid IP address."
        case .toolNotFound(let path): return "whois was not found at \(path)."
        case .timedOut: return "The whois lookup timed out."
        case .failed(let message): return message.isEmpty ? "The whois lookup failed." : message
        }
    }
}

/// Runs the system `whois` tool for one IP address. The address is validated as
/// a strict IP literal and passed as a single argv entry (no shell involved),
/// so it can never be parsed as an option or a different host.
public struct WhoisClient: Sendable {
    public static let defaultPath = "/usr/bin/whois"
    /// Output beyond this is dropped (a hostile server could stream forever).
    public static let maxOutputBytes = 256 * 1024

    private let launchPath: String
    private let timeout: TimeInterval

    public init(launchPath: String = WhoisClient.defaultPath, timeout: TimeInterval = 15) {
        self.launchPath = launchPath
        self.timeout = timeout
    }

    /// The argv for a validated address, or `nil` when `address` is not an IP literal.
    public static func arguments(for address: String) -> [String]? {
        IPAddressParser.parse(address).map { [$0.address] }
    }

    public func lookup(_ address: String) async throws -> String {
        guard let arguments = Self.arguments(for: address) else { throw WhoisError.invalidAddress }
        let path = launchPath, timeout = timeout
        return try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                guard FileManager.default.isExecutableFile(atPath: path) else {
                    continuation.resume(throwing: WhoisError.toolNotFound(path)); return
                }
                let process = Process()
                process.executableURL = URL(fileURLWithPath: path)
                process.arguments = arguments
                // One pipe for stdout+stderr: a single reader can't deadlock on a
                // full second pipe.
                let pipe = Pipe()
                process.standardOutput = pipe
                process.standardError = pipe
                process.standardInput = FileHandle.nullDevice

                do { try process.run() } catch {
                    continuation.resume(throwing: error); return
                }

                let timedOut = Flag()
                let killer = DispatchWorkItem {
                    timedOut.set()
                    if process.isRunning { process.terminate() }
                }
                DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: killer)

                var data = Data()
                let reader = pipe.fileHandleForReading
                while true {
                    let chunk = reader.availableData
                    if chunk.isEmpty { break }
                    if data.count < Self.maxOutputBytes {
                        data.append(chunk.prefix(Self.maxOutputBytes - data.count))
                    }
                }
                process.waitUntilExit()
                killer.cancel()

                if timedOut.value { continuation.resume(throwing: WhoisError.timedOut); return }
                let text = String(decoding: data, as: UTF8.self)
                if process.terminationStatus != 0 && text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    continuation.resume(throwing: WhoisError.failed("whois exited with status \(process.terminationStatus)."))
                } else {
                    continuation.resume(returning: text)
                }
            }
        }
    }

    private final class Flag: @unchecked Sendable {
        private let lock = NSLock()
        private var flag = false
        func set() { lock.lock(); flag = true; lock.unlock() }
        var value: Bool { lock.lock(); defer { lock.unlock() }; return flag }
    }
}
