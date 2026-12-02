# Changelog

All notable changes to **TCPV4MAC-INTEL**. Format based on
[Keep a Changelog](https://keepachangelog.com/); this project follows
[Semantic Versioning](https://semver.org/).

This repository is the Intel (x86_64) compatible fork of
[TCPV4MAC](https://github.com/jensyleo/TCPV4MAC). Entries below either
originate here or are ported from upstream, adapted where this fork's
architecture differs.

## [Unreleased]

## [1.5.0] — 2026-12-01 — Ported from upstream

### Added
- **Connection event log** (⌘⌥L, toolbar Events button, or Connections ▸ Show Event Log): in-memory history of connections that appeared, changed state, or closed; filter, search, export to CSV, clear. Keeps the latest 5,000 events.
- **Remote hostnames**: opt-in reverse DNS (Settings ▸ Network, off by default) with a Remote Host column, inspector row, and Copy Remote Host. Local-network addresses are never looked up.
- **Whois**: "Whois Remote Address…" in the right-click menu (validated IP literal, no shell, 15 s timeout, output cap).
- Help topics for the event log, hostnames, and whois; `Scripts/package-release.sh` (.dmg + .zip).

### Changed
- CSV escaping, toolbar order reconciliation, and per-PID cache pruning now live in `TCPV4MACCore` as unit-tested implementations (core suite: 29 → 76 tests). A carriage return inside a CSV field is now quoted (RFC 4180).
- `SECURITY.md` replaced with upstream's rewrite (private reporting, supported versions, security model).

### Fixed
- `lsof` pipe draining now uses upstream's dedicated `PipeReader` (with a regression test), replacing this fork's `DataBox` workaround from 1.3.0.

### Fork adaptations (macOS 13 / Swift 5)
- `ContentUnavailableView` → `CompatUnavailableView`; two-parameter `onChange` → one-parameter; `eventLog` and `hostnameRevision` are `@Published` on the `ObservableObject` view model; manual side-panel inspector kept instead of `.inspector()`.

## [1.4.0] — 2026-09-07 — Ported from upstream

### Added
- Searchable Help window with a topic sidebar (what the app does, shortcuts,
  toolbar customization, row colors, filters, columns/inspector, right-click
  actions, export, admin mode, settings), replacing the single NSAlert-based
  Help panel.

## [1.3.0] — 2026-08-25 — Ported from upstream

### Fixed
- **Pipe deadlock (latent)** in `lsof` invocation: stdout and stderr are now drained concurrently instead of sequentially, removing a scenario where a full stderr pipe (e.g. many permission-denied warnings) could block the app from ever reading stdout.
- **Stale bundle ID for reused PIDs**: the process-enrichment cache keyed by PID is now pruned every refresh tick against the live PID set, so a PID recycled by the kernel to a different process no longer shows the previous process's cached bundle identifier.

### Changed
- Icon, bundle ID, and code-signature caches are now pruned every refresh tick against the live snapshot instead of growing unbounded for the app's entire session.
- Adapted the concurrent stdout/stderr drain in `LsofProvider` to use a
  small reference-type box instead of captured `var`s, avoiding a Swift 5
  "mutation of captured var in concurrently-executing code" warning that
  this fork's Swift 5 language mode surfaces (upstream targets Swift 6).

## [1.2.0] — 2026-08-24

### Added — 2026-08-24 · Customizable toolbar
- Ported upstream's AppKit-based toolbar bridge (`TCPV4MACToolbar.swift`):
  ⌘-drag to reorder, right-click "Customize Toolbar…" to show/hide, order
  persists on relaunch. Adapted `ContentView`'s toolbar wiring for this
  fork's `ObservableObject`-based view model and manual side-panel
  inspector (instead of `@Observable` / `.inspector()`, both macOS 14+).
- Refresh-rate toolbar item now shows a timer icon.

### Fixed — 2026-08-24 · Security fixes ported from upstream
- CWE-78 (shell injection): `SudoRelaunch`'s executable path is now passed
  as bash's positional `$0` argument instead of being interpolated into the
  script string.
- CWE-1236 (CSV formula injection): process/user names starting with `=`,
  `+`, `-`, `@`, tab, or CR are now prefixed with `'` in CSV exports.

### Added — 2026-07-16 · External dashboard card
- Added an **External** card to the dashboard (last card, right beside
  **Loopback**), mirroring the IPv4/IPv6 and TCP/UDP two-way switch cards.
  (Ported from upstream.)

### Fixed — 2026-07-16 · README corrections vs actual code
- Fixed highlight colors: "amber" not "yellow" (matches `RowColor.swift`), and
  documented the persistent unsigned/listening/loopback/root color cues.
- Fixed the export claim: no TXT export exists; JSON is clipboard-copy only,
  not a file export — only CSV is an actual file export.
- Fixed the roadmap: kill process is already shipped (Phase 1), not a
  Phase 4 item; only closing an individual connection remains a future item.
- Unlike upstream, the Architecture section still lists Combine: this fork
  genuinely uses `ObservableObject`/Combine instead of `@Observable`, as part
  of the macOS 13 / Intel compatibility changes below.

## [1.1.0] — 2026-07-14

### Added
- Intel (x86_64) Mac compatibility, as a universal binary alongside Apple
  Silicon (arm64):
  - Lowered `MACOSX_DEPLOYMENT_TARGET` from 26.0 to 13.0 (macOS 26 dropped
    Intel support).
  - Lowered `swift-tools-version` from 6.0 to 5.9 and `SWIFT_VERSION` from
    6.0 to 5.0 (Swift 6 requires Xcode 16 / macOS 14+).
  - Replaced `@Observable` (macOS 14+) with `ObservableObject`/`@Published`
    in `ConnectionsViewModel`, updating all consumers to
    `@ObservedObject`/`@StateObject`.
  - Replaced `.inspector()` (macOS 14+) with a manual `HStack` side panel in
    `ContentView`.
  - Added `CompatUnavailableView` as a macOS 13-compatible replacement for
    `ContentUnavailableView` (macOS 14+).

### Fixed
- Two concurrency diagnostics surfaced under Swift 5 language mode (missing
  `await` on a `@MainActor` call, actor-isolated dictionary mutation).

## [1.0.0] — 2026-07-02

First release. A complete, lightweight macOS TCP/UDP connection inspector
(Sysinternals-TCPView-inspired): live table, filters, search, inspector, color
rules, context menu, CSV/JSON copy & export, admin mode, settings, uninstaller.
