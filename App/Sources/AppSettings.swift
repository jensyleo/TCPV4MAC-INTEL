//
//  AppSettings.swift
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

/// `@AppStorage` keys shared between the main window and the Settings window.
enum SettingsKey {
    static let appearance = "appearance"
    static let showProcessIcons = "showProcessIcons"
    static let autoRefreshOnLaunch = "autoRefreshOnLaunch"
    /// Preferred terminal bundle id; "" (empty) = ask each time (show submenu).
    static let preferredTerminal = "preferredTerminal"
    /// Opt-in reverse DNS for remote addresses (each lookup is a DNS request).
    static let resolveHostnames = "resolveRemoteHostnames"
}

/// App appearance override.
enum AppAppearance: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var label: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}
