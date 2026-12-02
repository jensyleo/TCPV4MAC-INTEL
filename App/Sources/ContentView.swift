//
//  ContentView.swift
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
#if canImport(Darwin)
import Darwin
#endif

struct ContentView: View {
    @ObservedObject var model: ConnectionsViewModel
    @State private var selection = Set<Connection.ID>()
    @State private var showLegend = false
    @State private var showAdminSheet = false
    @State private var resetToken = 0
    @State private var toolbarController = TCPV4MACToolbarController()
    @Environment(\.openWindow) private var openWindow
    private let searchCoordinator: SearchFieldCoordinator
    @AppStorage("showInspector") private var showInspector = true
    @AppStorage(SettingsKey.appearance) private var appearance = AppAppearance.system.rawValue
    @AppStorage(SettingsKey.showProcessIcons) private var showProcessIcons = true
    @AppStorage(SettingsKey.autoRefreshOnLaunch) private var autoRefreshOnLaunch = true

    init(model: ConnectionsViewModel) {
        self.model = model
        searchCoordinator = SearchFieldCoordinator(
            getText: { model.searchText },
            setText: { model.searchText = $0 }
        )
    }

    /// Rows shown: search-filtered snapshot (the native table sorts internally).
    private var rows: [Connection] { model.visibleConnections }

    private func clearFiltersAndSearch() {
        model.searchText = ""
        model.filter.reset()
    }

    /// Friendly overlay when the table has no rows to show.
    @ViewBuilder private var emptyState: some View {
        if rows.isEmpty {
            if model.lastUpdated == nil && model.lastError == nil {
                // Initial load is sub-second — show nothing (no spinner flash, and
                // no misleading "No connections") until the first snapshot lands.
                Color.clear
            } else if let error = model.lastError {
                CompatUnavailableView {
                    Label("Couldn't read connections", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(error)
                } actions: {
                    Button("Retry") { model.refreshNow() }
                }
            } else if !model.searchText.isEmpty || model.filter.isActive {
                CompatUnavailableView {
                    Label("No matching connections", systemImage: "line.3.horizontal.decrease.circle")
                } description: {
                    Text("Nothing matches the current search or filters.")
                } actions: {
                    Button("Clear filters & search") { clearFiltersAndSearch() }
                }
            } else {
                CompatUnavailableView("No connections", systemImage: "network.slash")
            }
        }
    }

    /// Exports ALL connections to a CSV file chosen via a save panel.
    private func exportCSV() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.nameFieldStringValue = "tcpv4mac-connections.csv"
        panel.title = "Export connections"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        try? model.csvForAllConnections().write(to: url, atomically: true, encoding: .utf8)
    }

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                if let error = model.lastError {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(6)
                        .background(.orange.opacity(0.12))
                }

                DashboardView(model: model)
                Divider()
                ConnectionsTable(model: model, rows: rows, selection: $selection,
                                 resetToken: resetToken, showIcons: showProcessIcons,
                                 hostnameRevision: model.hostnameRevision)
                    .overlay { emptyState }
                Divider()
                statusBar
            }
            .frame(maxWidth: .infinity)

            if showInspector {
                Divider()
                InspectorView(details: model.selectedDetails)
                    .frame(width: 280)
            }
        }
        .sheet(isPresented: $showAdminSheet) { AdminPasswordSheet() }
        .preferredColorScheme(AppAppearance(rawValue: appearance)?.colorScheme)
        .onExitCommand { clearFiltersAndSearch() }
        .onChange(of: selection) { newValue in model.setSelection(newValue) }
        .popover(isPresented: $showLegend, arrowEdge: .bottom) { legend }
        .background(
            ToolbarHost(actions: toolbarActions, controller: toolbarController,
                        searchCoordinator: searchCoordinator)
        )
        .task {
            model.start()
            if !autoRefreshOnLaunch { model.setPaused(true) }
        }
    }

    private var statusBar: some View {
        HStack(spacing: 10) {
            if rows.count != model.totalCount {
                Text("Showing \(rows.count) of \(model.totalCount)")
            } else {
                Text("\(model.totalCount) connections")
            }
            if !selection.isEmpty {
                Text("· \(selection.count) selected").foregroundStyle(.secondary)
            }
            if model.isPaused {
                Label("Paused", systemImage: "pause.circle.fill").foregroundStyle(.orange)
            }
            if getuid() == 0 {
                Label("Admin (all users)", systemImage: "lock.shield.fill").foregroundStyle(.blue)
            }
            Spacer()
            Text("\(model.refreshCount) refreshes").foregroundStyle(.secondary).monospacedDigit()
            if let updated = model.lastUpdated {
                Text("· updated \(updated.formatted(date: .omitted, time: .standard))")
                    .foregroundStyle(.secondary)
            }
        }
        .font(.caption)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }

    /// Every toolbar item declared by this view, in default order — kept as
    /// a plain array so `TCPV4MACToolbarController` can reconcile it against
    /// the real, user-customizable `NSToolbar` (see `ToolbarAction`'s own
    /// doc comment for why this bridges to AppKit directly).
    private var toolbarActions: [ToolbarAction] {
        [
            ToolbarAction(id: "inspector", title: "Inspector", systemImage: "sidebar.right",
                          help: "Toggle inspector", kind: .button { showInspector.toggle() }),
            ToolbarAction(id: "pause", title: model.isPaused ? "Resume" : "Pause",
                          systemImage: model.isPaused ? "play.fill" : "pause.fill",
                          help: model.isPaused ? "Resume auto-refresh" : "Pause auto-refresh",
                          kind: .button { model.togglePause() }),
            ToolbarAction(id: "refresh", title: "Refresh", systemImage: "arrow.clockwise",
                          help: "Refresh now", kind: .button { model.refreshNow() }),
            ToolbarAction(id: "rate", title: model.interval.displayName, systemImage: "timer",
                          help: "Auto-refresh interval", kind: .menu(refreshRateMenu)),
            ToolbarAction(id: "filter", title: "Filter",
                          systemImage: model.filter.isActive
                              ? "line.3.horizontal.decrease.circle.fill"
                              : "line.3.horizontal.decrease.circle",
                          help: "Filter connections", kind: .menu(filterMenu)),
            ToolbarAction(id: "columns", title: "Columns", systemImage: "tablecells",
                          help: "Show or hide columns", kind: .menu(columnsMenu)),
            ToolbarAction(id: "clear", title: "Clear", systemImage: "xmark.circle",
                          isEnabled: model.filter.isActive || !model.searchText.isEmpty,
                          help: "Clear search and filters", kind: .button { clearFiltersAndSearch() }),
            ToolbarAction(id: "export", title: "Export", systemImage: "square.and.arrow.up",
                          help: "Export all connections to CSV", kind: .button { exportCSV() }),
            ToolbarAction(id: "events", title: "Events", systemImage: "list.bullet.rectangle",
                          help: "Show the connection event log", kind: .button { openWindow(id: "events") }),
            ToolbarAction(id: "legend", title: "Legend", systemImage: "paintpalette",
                          help: "Color legend", kind: .button { showLegend.toggle() }),
            ToolbarAction(id: "more", title: "More", systemImage: "ellipsis.circle",
                          help: "More actions", kind: .menu(moreMenu)),
        ]
    }

    private func refreshRateMenu() -> NSMenu {
        let menu = NSMenu()
        for rate in RefreshInterval.allCases {
            menu.addItem(ClosureMenuItem(title: rate.displayName, state: rate == model.interval ? .on : .off) {
                model.interval = rate
            })
        }
        return menu
    }

    private func filterMenu() -> NSMenu {
        let menu = NSMenu()
        func section(_ title: String, _ items: [(String, Binding<Bool>)]) {
            let header = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            header.isEnabled = false
            menu.addItem(header)
            for (label, binding) in items {
                menu.addItem(ClosureMenuItem(title: label, state: binding.wrappedValue ? .on : .off) {
                    binding.wrappedValue.toggle()
                })
            }
        }
        section("IP version", [("IPv4", $model.filter.ipv4), ("IPv6", $model.filter.ipv6)])
        menu.addItem(.separator())
        section("Protocol", [("TCP", $model.filter.tcp), ("UDP", $model.filter.udp)])
        menu.addItem(.separator())
        section("State", [("Listening", $model.filter.listening),
                           ("Established", $model.filter.established),
                           ("Other", $model.filter.otherState)])
        menu.addItem(.separator())
        section("Scope", [("Loopback", $model.filter.loopback), ("External", $model.filter.external)])
        menu.addItem(.separator())
        menu.addItem(ClosureMenuItem(title: "Reset filters", isEnabled: model.filter.isActive) {
            model.filter.reset()
        })
        return menu
    }

    private func columnsMenu() -> NSMenu {
        let menu = NSMenu()
        for col in ConnectionsTable.columns where col.id != "icon" {
            let hidden = model.isColumnHidden(col.id)
            menu.addItem(ClosureMenuItem(title: col.title, state: hidden ? .off : .on) {
                model.setColumn(col.id, hidden: !hidden)
            })
        }
        menu.addItem(.separator())
        menu.addItem(ClosureMenuItem(title: "Show All Columns", isEnabled: model.hasHiddenColumns) {
            model.showAllColumns()
        })
        menu.addItem(ClosureMenuItem(title: "Restore Default View") {
            resetToken += 1
        })
        return menu
    }

    private func moreMenu() -> NSMenu {
        let menu = NSMenu()
        if getuid() != 0 {
            menu.addItem(ClosureMenuItem(title: "Run as Administrator…") {
                showAdminSheet = true
            })
            menu.addItem(.separator())
        }
        menu.addItem(ClosureMenuItem(title: "Uninstall TCPV4MAC…") {
            Uninstaller.confirmAndUninstall()
        })
        return menu
    }

    private var legend: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Color legend").font(.headline)
            ForEach(RowStatus.allCases, id: \.self) { status in
                swatch(status.color, status.label)
            }
        }
        .padding(14)
    }

    private func swatch(_ color: Color, _ label: String) -> some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 12, height: 12)
            Text(label)
        }
        .font(.callout)
    }
}
