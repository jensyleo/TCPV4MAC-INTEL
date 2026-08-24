//
//  TCPV4MACToolbar.swift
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

import AppKit
import SwiftUI

/// A plain `NSMenuItem` that carries its own action as a closure instead of
/// a target/selector pair, so `TCPV4MACToolbarController` can build menus
/// (filter, columns, refresh rate, "More…") straight from SwiftUI-side
/// closures without a matching `@objc` method per action.
final class ClosureMenuItem: NSMenuItem {
    private var handler: () -> Void = {}

    convenience init(title: String, state: NSControl.StateValue = .off, isEnabled: Bool = true, handler: @escaping () -> Void) {
        self.init(title: title, action: #selector(fire), keyEquivalent: "")
        target = self
        self.state = state
        self.isEnabled = isEnabled
        self.handler = handler
    }

    @objc private func fire() { handler() }
}

/// One toolbar item declared by `ContentView` and kept in sync with a real,
/// hand-built `NSToolbar` by `TCPV4MACToolbarController`. Two things ruled
/// out SwiftUI's own declarative toolbar for this:
///
/// - `.toolbar { ToolbarItemGroup { ... } }` (the original) has no
///   `allowsUserCustomization` at all — no "Customize Toolbar…", no
///   ⌘-drag reordering.
/// - `.toolbar(id:) { ToolbarItem(id:) { ... } }` (tried 2026-08-20) DOES
///   turn `allowsUserCustomization` on, but jensyleo found live that a
///   ⌘-drag reorder snaps straight back: this app's `ConnectionsViewModel`
///   updates every ~1s (auto-refresh), `ContentView.body` re-renders on
///   every tick, and SwiftUI rebuilds the toolbar content from that same
///   fixed source-code order on every rebuild — undoing the user's drag
///   before AppKit's own autosave has a chance to stick.
///
/// Bridging to a real, hand-built `NSToolbar` sidesteps both: the
/// `NSToolbar` itself, once installed, owns its own
/// item order/visibility going forward — `setActions` below only ever
/// refreshes existing items' dynamic state (title/enabled/image), it never
/// rebuilds the item list itself on every call.
struct ToolbarAction: Identifiable {
    enum Kind {
        case button(() -> Void)
        /// Rebuilt fresh every time the menu is about to open, so toggle
        /// state (filter/columns) always reflects the current model.
        case menu(() -> NSMenu)
    }
    let id: String
    let title: String
    var systemImage: String?
    var isEnabled: Bool = true
    var help: String = ""
    var showsLabel: Bool = true
    var kind: Kind
}

/// Owns the window's real `NSToolbar` and keeps it in sync with the
/// declarative `[ToolbarAction]` list `ContentView` recomputes on every
/// render. A single "main" region is enough for this app.
@MainActor
final class TCPV4MACToolbarController: NSObject, NSToolbarDelegate {
    // `.v2` — deliberately a fresh identifier, never reused from the first
    // attempt (2026-08-20) at this same bridge. That attempt's toolbar
    // ended up saved with `autosavesConfiguration` under the OLD identifier
    // with "TB Display Mode" = 3 (label-only, from a mid-fix state) baked
    // into `~/Library/Preferences/com.jensyleo.tcpv4mac.plist` — every
    // later code fix to the display mode kept getting silently overridden
    // by that stale saved value on relaunch, which looked exactly like
    // "the icons keep disappearing" even after the code was already
    // correct. A fresh identifier starts with no saved state at all.
    static let toolbarIdentifier = "TCPV4MAC.mainToolbar.v2"
    static let searchItemID = NSToolbarItem.Identifier("search")

    // `autosavesConfiguration` turned out to only ever persist display/icon
    // size mode across launches (confirmed live, 2026-08-20 — reading
    // `~/Library/Preferences/com.jensyleo.tcpv4mac.plist` after a manual
    // ⌘-drag reorder showed "TB Display Mode" saved but no "TB Item
    // Identifiers" key at all), so a user's reorder looked like it "didn't
    // work": it moved on screen for the rest of that session, then reverted
    // on the next launch. Item ORDER is persisted explicitly here instead,
    // independent of whatever AppKit's own autosave does or doesn't do.
    private static let orderDefaultsKey = "TCPV4MAC.toolbarOrder.v2"

    private var actionsByID: [String: ToolbarAction] = [:]
    private var orderedIDs: [String] = []
    private weak var toolbar: NSToolbar?
    private var searchCoordinator: SearchFieldCoordinator?

    private func loadSavedOrder() -> [String]? {
        UserDefaults.standard.array(forKey: Self.orderDefaultsKey) as? [String]
    }

    private func saveCurrentOrder(_ toolbar: NSToolbar) {
        let ids = toolbar.items.map(\.itemIdentifier.rawValue).filter { actionsByID[$0] != nil }
        UserDefaults.standard.set(ids, forKey: Self.orderDefaultsKey)
    }

    /// The saved order, with any ids it doesn't mention (new actions added
    /// since the user last reordered) appended at the end in their normal
    /// declared order, and any ids it mentions that no longer exist dropped.
    private func mergedOrder(current: [String], saved: [String]?) -> [String] {
        guard let saved else { return current }
        let currentSet = Set(current)
        let kept = saved.filter { currentSet.contains($0) }
        let newOnes = current.filter { !saved.contains($0) }
        return kept + newOnes
    }

    func install(on window: NSWindow, search: SearchFieldCoordinator, actions: [ToolbarAction]) {
        searchCoordinator = search
        if let existing = window.toolbar, existing.identifier == Self.toolbarIdentifier {
            toolbar = existing
            return
        }
        // Seed `orderedIDs`/`actionsByID` with the saved order BEFORE the
        // toolbar is attached to the window — `toolbarDefaultItemIdentifiers`
        // (queried once, right as the toolbar first builds its items) reads
        // `orderedIDs`, so this is the only point where a restored order
        // actually takes effect.
        orderedIDs = mergedOrder(current: actions.map(\.id), saved: loadSavedOrder())
        for action in actions { actionsByID[action.id] = action }

        let toolbar = NSToolbar(identifier: Self.toolbarIdentifier)
        toolbar.delegate = self
        toolbar.allowsUserCustomization = true
        toolbar.autosavesConfiguration = true
        // Every action carries a `systemImage` — `.default` displays icon+label,
        // matching the original SwiftUI `.toolbar { Label(...) }` look.
        toolbar.displayMode = .default
        window.toolbar = toolbar
        window.toolbarStyle = .unified
        self.toolbar = toolbar
    }

    /// Declares (or replaces) the full current action list. Existing items
    /// already on the real toolbar only ever have their dynamic state
    /// (enabled/help/title/image) refreshed in place — order and visibility
    /// are the user's own to manage once installed, which is the whole
    /// point: this method must NEVER remove+reinsert an item that's simply
    /// unchanged, or a user's manual reorder would be undone on the very
    /// next refresh (auto-refresh ticks every ~1s in this app).
    func setActions(_ newActions: [ToolbarAction]) {
        let previousIDs = Set(orderedIDs)
        let newIDs = newActions.map(\.id)
        orderedIDs = newIDs
        for action in newActions { actionsByID[action.id] = action }

        guard let toolbar else { return }
        reconcile(previousIDs: previousIDs, newIDs: newIDs, toolbar: toolbar)
        for item in toolbar.items {
            guard let spec = actionsByID[item.itemIdentifier.rawValue] else { continue }
            item.toolTip = spec.help
            item.label = spec.title
            if let menuItem = item as? NSMenuToolbarItem, case let .menu(build) = spec.kind {
                menuItem.menu = build()
                menuItem.isEnabled = spec.isEnabled
            } else {
                item.isEnabled = spec.isEnabled
                if let systemImage = spec.systemImage {
                    item.image = NSImage(systemSymbolName: systemImage, accessibilityDescription: spec.title)
                }
            }
        }
        // Cheap (a handful of ids, once per ~1s auto-refresh tick) — this is
        // what actually makes a manual ⌘-drag reorder survive a relaunch,
        // since AppKit's own `autosavesConfiguration` doesn't (see this
        // controller's own doc comment on `orderDefaultsKey`).
        saveCurrentOrder(toolbar)
    }

    // Only sets, never `Set<String>` iteration order, decide the actual
    // insertion sequence below — an unordered `Set` iteration here would
    // scramble the on-screen order randomly on every launch. And this whole
    // method is a no-op whenever
    // the id *set* is unchanged (guarded above `setActions`'s per-item
    // loop) — the real protection against undoing a user's drag reorder.
    private func reconcile(previousIDs: Set<String>, newIDs: [String], toolbar: NSToolbar) {
        let newIDSet = Set(newIDs)
        guard previousIDs != newIDSet else { return }
        for id in previousIDs.subtracting(newIDSet) {
            if let index = toolbar.items.firstIndex(where: { $0.itemIdentifier.rawValue == id }) {
                toolbar.removeItem(at: index)
            }
        }
        for id in newIDs where !previousIDs.contains(id) {
            guard !toolbar.items.contains(where: { $0.itemIdentifier.rawValue == id }) else { continue }
            toolbar.insertItem(withItemIdentifier: NSToolbarItem.Identifier(rawValue: id), at: toolbar.items.count)
        }
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [Self.searchItemID] + orderedIDs.map { NSToolbarItem.Identifier(rawValue: $0) }
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        toolbarDefaultItemIdentifiers(toolbar) + [.flexibleSpace]
    }

    func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier, willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        if itemIdentifier == Self.searchItemID {
            let item = NSSearchToolbarItem(itemIdentifier: itemIdentifier)
            item.label = "Search"
            item.toolTip = "Search process, IP, port, PID…"
            item.searchField.delegate = searchCoordinator
            item.searchField.stringValue = searchCoordinator?.currentText() ?? ""
            searchCoordinator?.field = item.searchField
            return item
        }

        guard let spec = actionsByID[itemIdentifier.rawValue] else { return nil }

        if case let .menu(build) = spec.kind {
            let item = NSMenuToolbarItem(itemIdentifier: itemIdentifier)
            item.label = spec.title
            item.paletteLabel = spec.title
            item.toolTip = spec.help
            item.menu = build()
            if let systemImage = spec.systemImage {
                item.image = NSImage(systemSymbolName: systemImage, accessibilityDescription: spec.title)
            }
            item.showsIndicator = true
            return item
        }

        // Plain, view-less `NSToolbarItem`: every action here carries a
        // `systemImage`, so AppKit's own built-in icon+label layout —
        // governed by `toolbar.displayMode` — renders it correctly on its
        // own, matching the original SwiftUI look. No custom `NSButton`
        // view is needed (that was tried first and, combined with the
        // stale-saved-config bug above, looked broken).
        let item = NSToolbarItem(itemIdentifier: itemIdentifier)
        item.label = spec.title
        item.paletteLabel = spec.title
        item.toolTip = spec.help
        item.isEnabled = spec.isEnabled
        item.target = self
        item.action = #selector(performAction(_:))
        if let systemImage = spec.systemImage {
            item.image = NSImage(systemSymbolName: systemImage, accessibilityDescription: spec.title)
        }
        return item
    }

    @objc private func performAction(_ sender: NSToolbarItem) {
        guard case let .button(action) = actionsByID[sender.itemIdentifier.rawValue]?.kind else { return }
        action()
    }
}

/// Bridges the toolbar's `NSSearchField` to `ConnectionsViewModel.searchText`
/// (a plain `String`, not a SwiftUI `Binding` — the search field is real
/// AppKit, outside SwiftUI's view tree) in both directions: typing updates
/// the model, and an external change (the toolbar's own "Clear" button)
/// updates the field.
@MainActor
final class SearchFieldCoordinator: NSObject, NSSearchFieldDelegate {
    private let getText: () -> String
    private let setText: (String) -> Void
    weak var field: NSSearchField?

    init(getText: @escaping () -> String, setText: @escaping (String) -> Void) {
        self.getText = getText
        self.setText = setText
    }

    func currentText() -> String { getText() }

    /// Call after `getText()`'s underlying value changes from elsewhere
    /// (e.g. the "Clear" toolbar button) so the field's own text matches.
    func syncFromModel() {
        let text = getText()
        if field?.stringValue != text { field?.stringValue = text }
    }

    func controlTextDidChange(_ obscuredNotification: Notification) {
        guard let field = obscuredNotification.object as? NSSearchField else { return }
        setText(field.stringValue)
    }
}

/// Installs/updates `TCPV4MACToolbarController`'s real `NSToolbar` on this
/// view's own window — an invisible, zero-size bridge, since SwiftUI has no
/// API to reach the containing `NSWindow` directly from a nested view's
/// body. Meant to be attached via `.background(...)` so it doesn't affect
/// layout.
struct ToolbarHost: NSViewRepresentable {
    let actions: [ToolbarAction]
    let controller: TCPV4MACToolbarController
    let searchCoordinator: SearchFieldCoordinator

    func makeNSView(context: Context) -> NSView {
        NSView(frame: .zero)
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        // `nsView.window` is nil until AppKit has actually attached this
        // view into a window's view hierarchy, which hasn't necessarily
        // happened yet on the very first `updateNSView` call — deferred to
        // the next run-loop turn, and bursts of renders (typing, dragging a
        // selection, the ~1s auto-refresh tick) are coalesced into a single
        // pending apply.
        context.coordinator.pendingActions = actions
        searchCoordinator.syncFromModel()
        guard !context.coordinator.isScheduled else { return }
        context.coordinator.isScheduled = true
        let coordinator = context.coordinator
        DispatchQueue.main.async { [weak nsView] in
            coordinator.isScheduled = false
            guard let nsView, let window = nsView.window, let actions = coordinator.pendingActions else { return }
            controller.install(on: window, search: searchCoordinator, actions: actions)
            controller.setActions(actions)
        }
    }

    @MainActor
    final class Coordinator {
        var pendingActions: [ToolbarAction]?
        var isScheduled = false
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }
}
