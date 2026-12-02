# Security Policy

This repository is the Intel (x86_64) compatible fork of [TCPV4MAC](https://github.com/jensyleo/TCPV4MAC). Security fixes originate upstream and are ported here; the policy below is upstream's, and applies equally to this fork (macOS 13+, Swift 5 language mode).

## Supported versions

Only the latest release receives security fixes. Please update before reporting.

## Reporting a vulnerability

Please report vulnerabilities privately rather than in a public issue:

- Use **Report a vulnerability** in this repository's **Security** tab (GitHub private vulnerability reporting), or
- email **jensyleo@live.com**.

Include a description, steps to reproduce, the potential impact, and a suggested fix if you have one. Reports are reviewed and answered promptly.

## Security model

TCPV4MAC is a **read-only inspector** that cannot run in the App Sandbox (it must spawn `lsof` and inspect other processes), so it is distributed outside the Mac App Store as an ad-hoc signed, **non-notarized** app. Things worth knowing:

- **Normal mode** runs as the current user and only sees that user's sockets.
- **Run as Administrator** validates the password with `sudo -S -k`, piping it through **stdin** (never argv or logs), then relaunches the app as root. The executable path is passed to `bash` as the positional parameter `$0`, never interpolated into the script string.
- **Kill Process** is the only action that affects other processes; it asks for confirmation and sends `SIGTERM`.
- **Whois** and **reverse DNS** only ever receive a strict IP literal (validated with `inet_pton`). Whois runs `/usr/bin/whois` with that address as a single argv entry — no shell — with a 15 s timeout and a 256 KB output cap. Reverse DNS is opt-in and never looks up private, link-local, loopback, or multicast addresses.
- **CSV exports** neutralize spreadsheet formula injection (see CWE-1236 below).
- No data is sent anywhere by the app itself; there is no telemetry and no network access other than the opt-in DNS lookups and the whois lookups you request.
- Downloads: only use the `.dmg`/`.zip` from this repository's GitHub Releases. Because the app is not notarized, macOS shows a Gatekeeper warning on first launch.

## Security fixes

### v1.2.0

#### CWE-78 — OS command injection (`SudoRelaunch.swift`)
The bundle's executable path was string-interpolated into a `bash -c` command executed as root. A path containing a single quote (for example `/Users/Jensy's Mac/TCPV4MAC.app`) could break out of the quoting and inject commands. The path is now passed as bash's positional parameter `$0`, so no path can alter the script.

#### CWE-1236 — CSV formula injection
Process and user names are attacker-influenceable, and a CSV is meant to be opened in Excel or Numbers. A value starting with `=`, `+`, `-`, `@`, tab, or carriage return would be evaluated as a formula. Such values are now prefixed with `'`. Since v1.5.0 this lives in one place, `CSV.escape` in `TCPV4MACCore`, covered by unit tests.

### v1.3.0

A review of the whole code base found no further security issues. Three lower-severity defects were fixed: a latent `lsof` pipe deadlock, stale per-PID caches (a recycled PID could show a previous process's bundle id), and unbounded cache growth.

## Dependencies

The app has **no third-party dependencies**: only Apple frameworks and the Swift standard library.
