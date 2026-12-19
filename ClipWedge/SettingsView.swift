//
//  SettingsView.swift
//  ClipWedge
//

import SwiftUI

struct SettingsView: View {
    @AppStorage(SettingsKey.keyDelayMs) private var keyDelayMs = 20
    @AppStorage(SettingsKey.newlineDelayMs) private var newlineDelayMs = 200
    @AppStorage(SettingsKey.clickDelayMs) private var clickDelayMs = 300
    @AppStorage(SettingsKey.trimTrailingNewline) private var trimTrailingNewline = true
    @AppStorage(SettingsKey.stripLeadingWhitespace) private var stripLeadingWhitespace = true

    var body: some View {
        Form {
            Section {
                Stepper("Delay between keystrokes: \(keyDelayMs) ms", value: $keyDelayMs, in: 0...500, step: 5)
                Text("Increase this if characters are dropped or reordered in the console session.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Stepper("Delay after each line break: \(newlineDelayMs) ms", value: $newlineDelayMs, in: 0...2000, step: 50)
                Stepper("Delay after click: \(clickDelayMs) ms", value: $clickDelayMs, in: 0...3000, step: 50)
            }
            Section {
                Toggle("Strip trailing newlines", isOn: $trimTrailingNewline)
                Text("Prevents a copied command from being executed automatically.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Toggle("Strip indentation from each line", isOn: $stripLeadingWhitespace)
                Text("Use when the target auto-indents (shells, editors), so pasted lines don't drift right. Turn off for indentation-sensitive text like YAML or Python typed into a plain field.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section {
                Text("Hotkey: \(PasteController.hotKeyDescription) types the clipboard at the current cursor. Press Esc to stop typing.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 420)
        .fixedSize()
    }
}

#Preview {
    SettingsView()
}
