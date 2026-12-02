//
//  EventLogView.swift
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
import UniformTypeIdentifiers
import TCPV4MACCore

/// "Connection Event Log" window: the in-memory history of connections that
/// appeared, changed state, or closed while the app was running.
struct EventLogView: View {
    @ObservedObject var model: ConnectionsViewModel
    @State private var filter: Filter = .all
    @State private var query = ""

    enum Filter: String, CaseIterable, Identifiable {
        case all = "All", added = "Added", removed = "Removed", changed = "Changed"
        var id: String { rawValue }

        func includes(_ kind: ConnectionChangeKind) -> Bool {
            switch self {
            case .all: return true
            case .added: return kind == .added
            case .removed: return kind == .removed
            case .changed: return kind == .modified
            }
        }
    }

    /// Newest first.
    private var events: [LoggedEvent] {
        let needle = query.trimmingCharacters(in: .whitespaces).lowercased()
        return model.eventLog.events.reversed().filter { event in
            filter.includes(event.kind) && (needle.isEmpty || Self.searchText(event).contains(needle))
        }
    }

    var body: some View {
        let shown = events
        Table(shown) {
            TableColumn("Time") { e in
                Text(e.date, format: .dateTime.hour().minute().second()).monospacedDigit()
            }.width(min: 70, ideal: 80)
            TableColumn("Event") { e in
                Label(Self.title(e.kind), systemImage: Self.symbol(e.kind)).foregroundStyle(Self.color(e.kind))
            }.width(min: 95, ideal: 105)
            TableColumn("Application") { e in Text(verbatim: e.connection.processName) }
                .width(min: 90, ideal: 130)
            TableColumn("PID") { e in Text(String(e.connection.pid)).monospacedDigit() }
                .width(min: 50, ideal: 60)
            TableColumn("Proto") { e in Text(e.connection.protocolType.rawValue) }
                .width(min: 45, ideal: 52)
            TableColumn("Local") { e in
                Text(verbatim: "\(e.connection.localIP):\(e.connection.localPort)").monospacedDigit()
            }.width(min: 120, ideal: 165)
            TableColumn("Remote") { e in
                Text(Self.remoteText(e.connection)).monospacedDigit()
            }.width(min: 120, ideal: 170)
            TableColumn("State") { e in Text(verbatim: Self.stateText(e)) }
                .width(min: 100, ideal: 190)
        }
        .overlay {
            if shown.isEmpty {
                if model.eventLog.count == 0 {
                    CompatUnavailableView(
                        "No events yet", systemImage: "list.bullet.rectangle",
                        description: Text("Connections that appear, change state, or close while TCPV4MAC is running are listed here. Nothing is saved to disk."))
                } else {
                    CompatUnavailableView.search(text: query)
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            HStack {
                Text(shown.count == model.eventLog.count
                     ? "\(shown.count) events"
                     : "Showing \(shown.count) of \(model.eventLog.count) events")
                Spacer()
                Text("Keeps the latest \(model.eventLog.capacity) · cleared on quit")
                    .foregroundStyle(.secondary)
            }
            .font(.caption)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(.bar)
        }
        .searchable(text: $query, prompt: "Filter events")
        .toolbar {
            ToolbarItem {
                Picker("Event type", selection: $filter) {
                    ForEach(Filter.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            ToolbarItem {
                Button { export(shown) } label: { Label("Export", systemImage: "square.and.arrow.up") }
                    .help("Export the events shown to a CSV file")
                    .disabled(shown.isEmpty)
            }
            ToolbarItem {
                Button { model.clearEventLog() } label: { Label("Clear", systemImage: "trash") }
                    .help("Clear the event log")
                    .disabled(model.eventLog.count == 0)
            }
        }
        .frame(minWidth: 760, minHeight: 320)
        .navigationTitle("Connection Event Log")
    }

    // MARK: Formatting

    private static func title(_ kind: ConnectionChangeKind) -> String {
        switch kind {
        case .added: return "Added"
        case .removed: return "Removed"
        case .modified: return "Changed"
        }
    }

    private static func symbol(_ kind: ConnectionChangeKind) -> String {
        switch kind {
        case .added: return "plus.circle.fill"
        case .removed: return "minus.circle.fill"
        case .modified: return "arrow.triangle.2.circlepath.circle.fill"
        }
    }

    private static func color(_ kind: ConnectionChangeKind) -> Color {
        switch kind {
        case .added: return RowStatus.added.color
        case .removed: return RowStatus.removed.color
        case .modified: return RowStatus.modified.color
        }
    }

    private static func remoteText(_ c: Connection) -> String {
        guard let ip = c.remoteIP else { return "—" }
        return "\(ip):\(c.remotePort ?? 0)"
    }

    private static func stateText(_ e: LoggedEvent) -> String {
        let current = e.connection.state?.displayName ?? "—"
        if e.kind == .modified, let previous = e.previousState, previous != e.connection.state {
            return "\(previous.displayName) → \(current)"
        }
        return current
    }

    private static func searchText(_ e: LoggedEvent) -> String {
        let c = e.connection
        return "\(title(e.kind)) \(c.processName) \(c.pid) \(c.user) \(c.protocolType.rawValue) "
            + "\(c.localIP):\(c.localPort) \(remoteText(c)) \(stateText(e))".lowercased()
    }

    // MARK: Export

    private func export(_ events: [LoggedEvent]) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.nameFieldStringValue = "tcpv4mac-events.csv"
        panel.title = "Export connection events"
        guard panel.runModal() == .OK, let url = panel.url else { return }

        let stamp = ISO8601DateFormatter()
        var lines = [CSV.row(["Time", "Event", "Application", "PID", "User", "Protocol", "State",
                              "Previous State", "Local Address", "Local Port", "Remote Address", "Remote Port"])]
        for e in events.reversed() {   // chronological in the file
            let c = e.connection
            lines.append(CSV.row([
                stamp.string(from: e.date), Self.title(e.kind), c.processName, "\(c.pid)", c.user,
                c.protocolType.rawValue, c.state?.displayName ?? "", e.previousState?.displayName ?? "",
                c.localIP, "\(c.localPort)", c.remoteIP ?? "", c.remotePort.map(String.init) ?? "",
            ]))
        }
        do {
            try (lines.joined(separator: "\n") + "\n").write(to: url, atomically: true, encoding: .utf8)
        } catch {
            let alert = NSAlert(error: error)
            alert.messageText = "Couldn't export the events"
            alert.runModal()
        }
    }
}
