//
//  HelpTopic.swift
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

/// One page of the Help window — a sidebar of topics rather than one long
/// scrolling page, so a question has a place to be looked up rather than
/// scrolled to.
struct HelpTopic: Identifiable, Hashable {
    let id: String
    let title: String
    let symbol: String
    let sections: [HelpSection]

    static func == (lhs: HelpTopic, rhs: HelpTopic) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

struct HelpSection: Identifiable, Hashable {
    let id = UUID()
    var heading: String?
    var paragraphs: [String] = []
    /// Term-and-explanation rows, for actions/colors/settings enumerated
    /// one after another.
    var rows: [Row] = []

    struct Row: Identifiable, Hashable {
        let id = UUID()
        let term: String
        let detail: String
        /// A quiet tag beside the term — a default value, a keyboard shortcut.
        var note: String?
    }
}

enum HelpLibrary {
    static let topics: [HelpTopic] = [
        HelpTopic(id: "what-it-does", title: "What TCPV4MAC does", symbol: "sparkles", sections: [
            HelpSection(paragraphs: [
                "TCPV4MAC lists every TCP/UDP socket on the system and the process that owns it, refreshing on the interval you choose — a real-time, native alternative to running lsof or netstat by hand.",
                "Under the hood it runs lsof to enumerate connections and libproc to enrich each one with its owning process (icon, bundle id, code-signature, CPU/memory/thread metrics). Nothing here modifies a connection or process — the app only reads and reports; the one exception is deliberately killing a process yourself from the context menu.",
            ]),
            HelpSection(heading: "What it shows by default", paragraphs: [
                "Without elevated privileges, lsof can only see sockets owned by your own user account — connections belonging to root or other users won't appear. Use \"Run as Administrator…\" (⋯ menu) to see the whole system.",
            ]),
        ]),
        HelpTopic(id: "keyboard-shortcuts", title: "Keyboard Shortcuts", symbol: "keyboard", sections: [
            HelpSection(paragraphs: [
                "Only shortcuts TCPV4MAC itself actually implements — not every inherited standard macOS one (⌘W, ⌘Q, ⌘M), which every app already has and doesn't need repeating here.",
            ]),
            HelpSection(heading: "Connections menu", rows: [
                .init(term: "⌘R", detail: "Refresh the connection list immediately, without waiting for the next auto-refresh tick."),
                .init(term: "⌘⇧P", detail: "Pause or resume auto-refresh."),
                .init(term: "⌘⌥I", detail: "Show or hide the inspector."),
                .init(term: "⌘⌥L", detail: "Open the connection event log."),
            ]),
            HelpSection(heading: "Window & selection", rows: [
                .init(term: "⌘C", detail: "Copy the selected row(s) as tab-separated text."),
                .init(term: "⌘A", detail: "Select every visible connection."),
                .init(term: "Esc", detail: "Clear the current search text and any active filters."),
                .init(term: "Double-click a row", detail: "Opens the inspector for that connection (if hidden)."),
                .init(term: "Double-click a column divider", detail: "Auto-fits that column's width to its content."),
            ]),
        ]),
        HelpTopic(id: "toolbar", title: "Toolbar & customization", symbol: "menubar.rectangle", sections: [
            HelpSection(paragraphs: [
                "Right-click the toolbar (or ⌃-click it) and choose \"Customize Toolbar…\" to show or hide individual buttons, or drag any button while holding ⌘ to reorder it directly. The chosen order is remembered and restored the next time the app launches.",
            ]),
            HelpSection(heading: "Default buttons", rows: [
                .init(term: "Inspector", detail: "Shows or hides the detail panel for the selected process."),
                .init(term: "Pause / Resume", detail: "Freezes or resumes the live auto-refresh."),
                .init(term: "Refresh", detail: "Refreshes the list immediately."),
                .init(term: "Interval (timer icon)", detail: "Picks how often the list auto-refreshes."),
                .init(term: "Filter", detail: "Opens the filter menu — see \"Filtering and searching\"."),
                .init(term: "Columns", detail: "Shows or hides individual table columns, or restores the default view."),
                .init(term: "Clear", detail: "Clears the current search text and any active filters."),
                .init(term: "Export", detail: "Saves every current connection to a CSV file."),
                .init(term: "Events", detail: "Opens the connection event log — see \"Event log\"."),
                .init(term: "Legend", detail: "Shows the row-color legend."),
                .init(term: "More (⋯)", detail: "Run as Administrator…, Uninstall TCPV4MAC…"),
            ]),
        ]),
        HelpTopic(id: "row-colors", title: "Row colors & status", symbol: "paintpalette", sections: [
            HelpSection(rows: [
                .init(term: "Green", detail: "A connection that just appeared — highlighted briefly, then returns to normal."),
                .init(term: "Amber", detail: "A connection whose state changed since the last refresh — highlighted briefly."),
                .init(term: "Red", detail: "A connection that just closed — lingers briefly as a \"ghost\" row before disappearing."),
                .init(term: "Blue", detail: "A listening socket."),
                .init(term: "Purple", detail: "A loopback connection (127.0.0.1 / ::1)."),
                .init(term: "Gray", detail: "Owned by root or another user — only reachable while running as Administrator."),
                .init(term: "Orange", detail: "The owning binary has no recognized signing identity — unsigned or ad-hoc (no Developer ID / Apple authority)."),
            ]),
            HelpSection(heading: "Why CLOSED connections linger", paragraphs: [
                "A CLOSED socket can stay visible while the owning process still holds its file descriptor open — common with browser connection pools that reuse sockets. This is normal, not a bug: the row disappears once the process actually releases the descriptor.",
            ]),
        ]),
        HelpTopic(id: "filters-search", title: "Filtering and searching", symbol: "line.3.horizontal.decrease.circle", sections: [
            HelpSection(paragraphs: [
                "The search field matches process name, IP address, port, or PID as you type. The Filter menu narrows by category — IP version, protocol, state, and scope — and combines with an active search rather than replacing it.",
            ]),
            HelpSection(heading: "How filter categories combine", paragraphs: [
                "Categories combine with AND (a connection must satisfy every category with at least one option checked), while options within one category combine with OR. Unchecking every option in a category shows nothing for that category — this is intentional, not a bug.",
                "The dashboard's summary cards (TCP/UDP, Listening/Established, IPv4/IPv6, Loopback/External) are quick-filter shortcuts to the same underlying filters: click one to isolate it, click again to clear back to \"show all\".",
            ]),
        ]),
        HelpTopic(id: "columns-inspector", title: "Columns & the inspector", symbol: "tablecells", sections: [
            HelpSection(paragraphs: [
                "Right-click any column header, or use the toolbar's Columns menu, to show or hide individual columns. \"Columns → Restore Default View\" resets column order, width, visibility, and sort back to their defaults in one step.",
                "The inspector (⌘⌥I) shows full detail for the selected process — icon, bundle id, PID/PPID, user, architecture, code signature, executable path, CPU%, memory, thread count, and its number of open connections. When hostname resolution is on, it also shows the remote host of the selected connection.",
                "The \"Remote Host\" column stays hidden until \"Resolve remote hostnames\" is turned on in Settings.",
            ]),
        ]),
        HelpTopic(id: "context-menu", title: "Right-click actions", symbol: "cursorarrow.click", sections: [
            HelpSection(rows: [
                .init(term: "Copy Cell / Copy Row", detail: "Copies just the clicked cell, or the full selected row(s) as tab-separated text."),
                .init(term: "Copy as → CSV / JSON", detail: "Copies the selected row(s) in that format instead of plain tab-separated text."),
                .init(term: "Copy Remote Host", detail: "Copies the reverse-DNS name of the remote address. Shown only when hostname resolution is on and a name was found."),
                .init(term: "Whois Remote Address…", detail: "Opens a window with the whois record of the remote IP — see \"Hostnames & whois\"."),
                .init(term: "Reveal in Finder", detail: "Jumps straight to the owning process's executable on disk."),
                .init(term: "Open Terminal Here", detail: "Opens a terminal at the executable's location — the specific app used is configurable in Settings."),
                .init(term: "Kill Process", detail: "Sends SIGTERM to every process backing the selected row(s), after confirmation. A permission failure (another user's process, while not running as Administrator) shows an alert explaining why instead of silently doing nothing."),
            ]),
        ]),
        HelpTopic(id: "event-log", title: "Event log", symbol: "list.bullet.rectangle", sections: [
            HelpSection(paragraphs: [
                "The event log (⌘⌥L, or the toolbar's Events button) lists every connection that appeared, changed state, or closed while TCPV4MAC has been running — the history the live table only shows as a brief color flash.",
                "It lives in memory only: it keeps the latest 5,000 events, nothing is written to disk, and it is cleared when the app quits. The connections that already exist when the app starts are not logged as new.",
            ]),
            HelpSection(heading: "Reading the log", rows: [
                .init(term: "Added", detail: "A connection that was not in the previous refresh.", note: "Green"),
                .init(term: "Changed", detail: "A connection whose state changed. The State column shows the transition, for example SYN_SENT → ESTABLISHED.", note: "Amber"),
                .init(term: "Removed", detail: "A connection that is gone in the latest refresh.", note: "Red"),
            ]),
            HelpSection(heading: "Tools", rows: [
                .init(term: "All / Added / Removed / Changed", detail: "Narrows the list to one kind of event."),
                .init(term: "Filter events", detail: "Matches process, PID, user, protocol, addresses, ports, and state."),
                .init(term: "Export", detail: "Saves the events currently shown to a CSV file, oldest first."),
                .init(term: "Clear", detail: "Empties the log."),
            ]),
            HelpSection(paragraphs: [
                "Events are detected between refreshes, so a connection that opens and closes entirely within one refresh interval is never seen. Shorten the interval in the toolbar to catch more.",
            ]),
        ]),
        HelpTopic(id: "hostnames-whois", title: "Hostnames & whois", symbol: "globe", sections: [
            HelpSection(heading: "Remote hostnames (reverse DNS)", paragraphs: [
                "Turn on \"Resolve remote hostnames\" in Settings to fill the Remote Host column with the DNS name of each remote IP. It is off by default because every lookup is a DNS request that leaves this Mac, through whichever resolver the system uses.",
                "Lookups run in the background and never slow the table down. Results are cached, failed lookups are not retried on every refresh, and only addresses currently in the list are kept. Many addresses simply have no reverse name — those rows keep showing a dash.",
                "Addresses on your own network — private ranges such as 192.168.x.x and 10.x.x.x, link-local, loopback, and multicast — are never looked up. That keeps those queries off the network and means macOS never asks TCPV4MAC for Local Network access.",
            ]),
            HelpSection(heading: "Whois", paragraphs: [
                "Right-click a connection and choose \"Whois Remote Address…\" to see who an address belongs to. TCPV4MAC runs the system whois tool for that one IP address and shows its output in a window you can copy from.",
                "Only the IP address is sent, to the servers whois contacts. The address is checked to be a plain IP literal before anything runs, and a lookup that hangs is stopped after 15 seconds.",
            ]),
        ]),
        HelpTopic(id: "export", title: "Exporting connections", symbol: "square.and.arrow.up", sections: [
            HelpSection(paragraphs: [
                "The toolbar's Export button saves every current connection — not just what's visible after search/filters — to a CSV file you choose. For just the selected rows, use the context menu's \"Copy as → CSV\" or \"→ JSON\" instead, which copies to the clipboard rather than saving a file.",
            ]),
        ]),
        HelpTopic(id: "admin-mode", title: "Run as Administrator", symbol: "lock.shield", sections: [
            HelpSection(paragraphs: [
                "Without elevated privileges, lsof only sees your own user's connections. The ⋯ menu's \"Run as Administrator…\" opens an in-app password sheet — the password is validated with sudo and never appears in any log — and relaunches the app with root privileges so it can see every connection on the system, including root's and other users'.",
                "An \"Admin (all users)\" badge appears in the status bar while running elevated. The option disappears from the menu once already running as Administrator.",
            ]),
        ]),
        HelpTopic(id: "settings", title: "Settings", symbol: "gearshape", sections: [
            HelpSection(rows: [
                .init(term: "Appearance", detail: "System, Light, or Dark."),
                .init(term: "Auto-refresh interval", detail: "How often the list refreshes automatically — persists across launches."),
                .init(term: "Auto-refresh on launch", detail: "Whether the app starts already refreshing, or paused."),
                .init(term: "Show process icons", detail: "Toggles the process icon column."),
                .init(term: "Resolve remote hostnames", detail: "Looks up the name of each remote IP through the system DNS resolver and fills the Remote Host column.", note: "Off by default"),
                .init(term: "Preferred terminal", detail: "Which terminal app \"Open Terminal Here\" uses."),
            ]),
        ]),
    ]
}
