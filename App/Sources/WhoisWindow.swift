//
//  WhoisWindow.swift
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

import SwiftUI
import AppKit
import TCPV4MACCore

/// A standalone window showing the result of `whois` for one remote address.
/// Each request gets its own window, retained until it is closed.
@MainActor
final class WhoisWindowController: NSObject, NSWindowDelegate {
    private static var open: [ObjectIdentifier: WhoisWindowController] = [:]
    private let window: NSWindow

    /// Opens a whois window for `address`. Anything that isn't a strict IP
    /// literal is ignored — it never reaches the subprocess.
    static func show(address: String) {
        guard let parsed = IPAddressParser.parse(address) else { return }
        let controller = WhoisWindowController(address: parsed.address)
        open[ObjectIdentifier(controller)] = controller
        controller.window.center()
        controller.window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private init(address: String) {
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 680, height: 520),
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered, defer: false)
        super.init()
        window.title = "Whois — \(address)"
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentViewController = NSHostingController(
            rootView: WhoisView(address: address, close: { [weak self] in self?.window.close() }))
    }

    func windowWillClose(_ notification: Notification) {
        Self.open[ObjectIdentifier(self)] = nil
    }
}

private struct WhoisView: View {
    let address: String
    let close: () -> Void
    @State private var phase: Phase = .loading

    enum Phase { case loading, done(String), failed(String) }

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch phase {
                case .loading:
                    ProgressView("Querying whois for \(address)…")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                case .done(let text):
                    ScrollView {
                        Text(text)
                            .font(.system(.callout, design: .monospaced))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                    }
                case .failed(let message):
                    CompatUnavailableView("Whois failed", systemImage: "exclamationmark.triangle",
                                           description: Text(message))
                }
            }
            Divider()
            HStack {
                Text("Only this IP address is sent, to the servers the system whois tool contacts.")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Copy") { copy() }.disabled(!isDone)
                Button("Reload") { Task { await load() } }
                Button("Close", action: close).keyboardShortcut(.cancelAction)
            }
            .padding(12)
        }
        .frame(minWidth: 520, minHeight: 360)
        .task { await load() }
    }

    private var isDone: Bool {
        if case .done = phase { return true }
        return false
    }

    private func copy() {
        guard case .done(let text) = phase else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    private func load() async {
        phase = .loading
        do {
            phase = .done(try await WhoisClient().lookup(address))
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }
}
