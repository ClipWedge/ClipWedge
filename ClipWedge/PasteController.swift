//
//  PasteController.swift
//  ClipWedge
//

import AppKit
import ApplicationServices
import Carbon.HIToolbox
import Observation

/// User-configurable settings, shared between the controller and SettingsView.
enum SettingsKey {
    static let keyDelayMs = "keyDelayMs"
    static let clickDelayMs = "clickDelayMs"
    static let newlineDelayMs = "newlineDelayMs"
    static let trimTrailingNewline = "trimTrailingNewline"
    static let stripLeadingWhitespace = "stripLeadingWhitespace"
}

@Observable
final class PasteController {
    enum Status {
        case idle
        case waitingForClick
        case typing
    }

    private(set) var status: Status = .idle

    /// Stored (rather than computed) so SwiftUI is notified when permission is granted.
    private(set) var isTrusted = AXIsProcessTrusted()

    private var typingTask: Task<Void, Never>?
    private var trustPollTask: Task<Void, Never>?
    private var clickMonitor: Any?
    private var escapeMonitor: Any?
    private let hotKey = GlobalHotKey()

    static let hotKeyDescription = "⌃⌘V"

    init() {
        UserDefaults.standard.register(defaults: [
            SettingsKey.keyDelayMs: 20,
            SettingsKey.clickDelayMs: 300,
            SettingsKey.newlineDelayMs: 200,
            SettingsKey.trimTrailingNewline: true,
            SettingsKey.stripLeadingWhitespace: true,
        ])
        hotKey.register(keyCode: kVK_ANSI_V, modifiers: controlKey | cmdKey) { [weak self] in
            self?.typeClipboardNow()
        }
        watchForTrust()
    }

    var statusSymbol: String {
        switch status {
        case .idle: "doc.on.clipboard"
        case .waitingForClick: "scope"
        case .typing: "keyboard"
        }
    }

    func requestAccessibility() {
        watchForTrust()
        // This registers the app in the Accessibility list, but macOS shows the
        // prompt only once per app, so later calls silently do nothing.
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        guard !AXIsProcessTrustedWithOptions(options) else { return }

        // Open the Accessibility pane directly so the request always has a visible result.
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    /// ClickPaste-style flow: arm, then type into whatever the user clicks next.
    func armClickToType() {
        guard ensureReady() else { return }
        cancel()
        status = .waitingForClick
        installEscapeMonitor()
        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseUp) { [weak self] _ in
            guard let self else { return }
            self.removeClickMonitor()
            let delay = UserDefaults.standard.integer(forKey: SettingsKey.clickDelayMs)
            self.startTyping(after: .milliseconds(delay))
        }
    }

    /// Types into the currently focused field (used by the global hotkey).
    func typeClipboardNow() {
        guard ensureReady() else { return }
        cancel()
        installEscapeMonitor()
        startTyping(after: .milliseconds(150))
    }

    func cancel() {
        typingTask?.cancel()
        typingTask = nil
        removeClickMonitor()
        removeEscapeMonitor()
        status = .idle
    }

    // MARK: - Private

    private func ensureReady() -> Bool {
        // Re-check here too, in case permission was revoked while the app was running.
        isTrusted = AXIsProcessTrusted()
        if !isTrusted {
            requestAccessibility()
            return false
        }
        return true
    }

    /// macOS doesn't notify apps when Accessibility permission is granted, so poll
    /// until it is. The check is cheap, and polling stops as soon as access is granted.
    private func watchForTrust() {
        guard trustPollTask == nil, !isTrusted else { return }
        trustPollTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self else { return }
                if AXIsProcessTrusted() {
                    self.isTrusted = true
                    self.trustPollTask = nil
                    return
                }
            }
        }
    }

    private func startTyping(after delay: Duration) {
        guard var text = NSPasteboard.general.string(forType: .string), !text.isEmpty else {
            NSSound.beep()
            cancel()
            return
        }
        if UserDefaults.standard.bool(forKey: SettingsKey.trimTrailingNewline) {
            // Avoid accidentally "pressing Enter" on a pasted shell command.
            while let last = text.last, last.isNewline { text.removeLast() }
        }
        if UserDefaults.standard.bool(forKey: SettingsKey.stripLeadingWhitespace) {
            text = Self.removingLineIndentation(from: text)
        }
        let keyDelay = Duration.milliseconds(max(0, UserDefaults.standard.integer(forKey: SettingsKey.keyDelayMs)))
        let newlineDelay = Duration.milliseconds(max(0, UserDefaults.standard.integer(forKey: SettingsKey.newlineDelayMs)))

        status = .typing
        typingTask = Task { [weak self] in
            try? await Task.sleep(for: delay)
            await KeystrokeTyper.waitForModifierRelease()
            await KeystrokeTyper().type(text, keyDelay: keyDelay, newlineDelay: newlineDelay)
            guard !Task.isCancelled else { return }
            self?.removeEscapeMonitor()
            self?.status = .idle
            self?.typingTask = nil
        }
    }

    /// Removes spaces and tabs at the start of every line. Targets that auto-indent
    /// (shells, editors, consoles) would otherwise add their own indentation on top of the
    /// pasted indentation, so each line drifts further right.
    /// Iterates Characters rather than splitting on "\n" because Swift treats "\r\n" as a
    /// single Character, which a split on "\n" would miss.
    static func removingLineIndentation(from text: String) -> String {
        var result = ""
        result.reserveCapacity(text.count)
        var atLineStart = true
        for character in text {
            if character.isNewline {
                atLineStart = true
                result.append(character)
            } else if atLineStart, character == " " || character == "\t" || character == "\u{00A0}" {
                continue
            } else {
                atLineStart = false
                result.append(character)
            }
        }
        return result
    }

    private func installEscapeMonitor() {
        guard escapeMonitor == nil else { return }
        escapeMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == UInt16(kVK_Escape) {
                self?.cancel()
            }
        }
    }

    private func removeClickMonitor() {
        if let clickMonitor { NSEvent.removeMonitor(clickMonitor) }
        clickMonitor = nil
    }

    private func removeEscapeMonitor() {
        if let escapeMonitor { NSEvent.removeMonitor(escapeMonitor) }
        escapeMonitor = nil
    }
}
