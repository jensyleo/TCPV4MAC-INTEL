//
//  TCPV4MACApp.swift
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
#if canImport(Darwin)
import Darwin
#endif

@main
struct TCPV4MACApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    // Shared so both the main window and the Settings window use one instance.
    @StateObject private var model = ConnectionsViewModel()
    @AppStorage("showInspector") private var showInspector = true

    init() {
        // Bail out early if another instance for this user is already running.
        SingleInstance.enforceOrExit()
    }

    var body: some Scene {
        // `Window` (not `WindowGroup`) → a single unique window. This also removes
        // the "New Window" command, so ⌘N can't spawn a second window.
        Window("TCPV4MAC", id: "main") {
            ContentView(model: model)
                .frame(minWidth: 960, minHeight: 540)
        }
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About TCPV4MAC") { showAboutPanel() }
            }
            CommandGroup(replacing: .help) {
                HelpMenuButton()
            }
            CommandMenu("Connections") {
                Button("Refresh Now") { model.refreshNow() }
                    .keyboardShortcut("r", modifiers: .command)
                Button(model.isPaused ? "Resume Auto-Refresh" : "Pause Auto-Refresh") {
                    model.togglePause()
                }
                .keyboardShortcut("p", modifiers: [.command, .shift])
                Divider()
                Button(showInspector ? "Hide Inspector" : "Show Inspector") {
                    showInspector.toggle()
                }
                .keyboardShortcut("i", modifiers: [.command, .option])
                EventLogMenuButton()
            }
        }

        Settings {
            SettingsView(model: model)
        }

        // Connection event log: a single, unique window as well.
        Window("Connection Event Log", id: "events") {
            EventLogView(model: model)
        }
        .defaultSize(width: 1120, height: 560)

        // `Window` (not `WindowGroup`): a single, unique window — opening
        // "Help" again while it's already showing just brings it forward
        // instead of spawning a second copy.
        Window("TCPV4MAC Help", id: "help") {
            HelpView()
        }
    }
}

/// A small, standalone `View` (not a bare `Button` inline in `.commands`)
/// purely so it can read `@Environment(\.openWindow)` — `CommandGroup`'s
/// content is itself `@ViewBuilder`, so any real `View` works here, but the
/// environment value isn't available directly inside `TCPV4MACApp`'s own
/// `body` the way it is once inside a child view's own body.
private struct EventLogMenuButton: View {
    @Environment(\.openWindow) private var openWindow
    var body: some View {
        Button("Show Event Log") { openWindow(id: "events") }
            .keyboardShortcut("l", modifiers: [.command, .option])
    }
}

private struct HelpMenuButton: View {
    @Environment(\.openWindow) private var openWindow
    var body: some View {
        Button("TCPV4MAC Help") { openWindow(id: "help") }
    }
}

/// Standard About panel with a GPLv3 notice + license link in the credits.
/// (Name, version and copyright come from the Info.plist automatically.)
@MainActor
func showAboutPanel() {
    let credits = NSMutableAttributedString(
        string: "A real-time TCP/UDP connection inspector for macOS.\n\nInspired by Sysinternals TCPView for Windows.\n\nFree software under the GNU General Public License v3.0 — with NO WARRANTY.\n",
        attributes: [
            .font: NSFont.systemFont(ofSize: 11),
            .foregroundColor: NSColor.secondaryLabelColor,
        ]
    )
    credits.append(NSAttributedString(
        string: "gnu.org/licenses/gpl-3.0",
        attributes: [
            .font: NSFont.systemFont(ofSize: 11),
            .link: URL(string: "https://www.gnu.org/licenses/gpl-3.0.html")!,
        ]
    ))
    NSApp.orderFrontStandardAboutPanel(options: [.credits: credits])
    NSApp.activate(ignoringOtherApps: true)
}

/// When the app runs as root (launched directly by the "Run as Administrator"
/// flow, not via LaunchServices), it doesn't grab focus on its own — pull it to
/// the front a few times once the normal instance has quit.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        guard getuid() == 0 else { return }
        for delay in [0.2, 1.0, 2.0] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                // `ignoringOtherApps:` is deprecated but it's the only reliable
                // way to force a directly-launched root app to the foreground.
                NSApp.activate(ignoringOtherApps: true)
                NSApp.windows.first?.makeKeyAndOrderFront(nil)
            }
        }
    }

    /// Quit the whole app when its window is closed (it's a single-window utility,
    /// so lingering with no window serves no purpose).
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}
