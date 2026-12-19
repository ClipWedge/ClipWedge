//
//  KeystrokeTyper.swift
//  ClipWedge
//

import AppKit
import Carbon.HIToolbox

/// A physical key plus whether Shift must be held to produce the desired character.
struct KeyStroke {
    let keyCode: CGKeyCode
    let shift: Bool
}

/// Types text by synthesizing real hardware-style key events.
/// Consoles translate the browser's `KeyboardEvent.code` into a scancode, so injecting Unicode strings on a
/// dummy key code produces the wrong characters. Instead, every character is mapped back to
/// the physical key on the current keyboard layout, and Shift is pressed as a separate key

struct KeystrokeTyper {
    private let keyMap: [Character: KeyStroke]
    private let source = CGEventSource(stateID: .hidSystemState)

    init() {
        keyMap = KeystrokeTyper.buildKeyMap()
    }

    /// Types `text` one character at a time, pausing `keyDelay` between characters and
    /// `newlineDelay` after each line break. Stops early if the surrounding task is cancelled.
    func type(_ text: String, keyDelay: Duration, newlineDelay: Duration) async {
        for character in text {
            if Task.isCancelled { return }
            if let stroke = keyMap[character] {
                await press(stroke)
            } else if let substitute = KeystrokeTyper.plainSubstitutes[character],
                      substitute.allSatisfy({ keyMap[$0] != nil }) {
                // Typographic look-alikes (smart quotes, non-breaking spaces, dashes) are
                // common in text copied from web pages and documents but have no physical
                // key, so consoles would drop them. Type the plain-keyboard equivalent instead.
                // An empty substitute means the character is invisible and is simply skipped.
                for (index, plain) in substitute.enumerated() {
                    if index > 0 { try? await Task.sleep(for: keyDelay) }
                    if let stroke = keyMap[plain] { await press(stroke) }
                }
            } else {
                // No physical key produces this character on the current layout (emoji,
                // accented letters, etc.). Fall back to Unicode injection; this works in
                // native apps and many VNC servers, but QEMU-style consoles may ignore it.
                postUnicode(character)
            }
            // After Return the remote side is often busy (shell prompt redraw, editor
            // auto-indent), and keys sent immediately afterwards can be dropped.
            try? await Task.sleep(for: character.isNewline ? max(keyDelay, newlineDelay) : keyDelay)
        }
    }

    /// Waits until the user has released all modifier keys (e.g. after pressing the hotkey),
    /// so held modifiers don't combine with the synthesized keystrokes in the remote session.
    static func waitForModifierRelease(timeout: Duration = .seconds(3)) async {
        let modifiers: CGEventFlags = [.maskCommand, .maskControl, .maskAlternate, .maskShift]
        let deadline = ContinuousClock.now + timeout
        while ContinuousClock.now < deadline,
              !CGEventSource.flagsState(.hidSystemState).intersection(modifiers).isEmpty {
            try? await Task.sleep(for: .milliseconds(20))
        }
    }

    // MARK: - Event posting

    private func press(_ stroke: KeyStroke) async {
        let flags: CGEventFlags = stroke.shift ? .maskShift : []
        // Hold each key long enough for the remote side to sample it. QEMU-based consoles
        // (e.g. Proxmox) feed a small emulated keyboard buffer and miss very short presses.
        let modifierGap = Duration.milliseconds(10)
        let holdTime = Duration.milliseconds(10)

        if stroke.shift {
            post(keyCode: CGKeyCode(kVK_Shift), keyDown: true, flags: .maskShift)
            try? await Task.sleep(for: modifierGap)
        }
        post(keyCode: stroke.keyCode, keyDown: true, flags: flags)
        try? await Task.sleep(for: holdTime)
        post(keyCode: stroke.keyCode, keyDown: false, flags: flags)
        if stroke.shift {
            try? await Task.sleep(for: modifierGap)
            post(keyCode: CGKeyCode(kVK_Shift), keyDown: false, flags: [])
        }
    }

    private func post(keyCode: CGKeyCode, keyDown: Bool, flags: CGEventFlags) {
        guard let event = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: keyDown) else { return }
        // Set flags explicitly so physically held modifiers never leak into the event.
        event.flags = flags
        event.post(tap: .cghidEventTap)
    }

    private func postUnicode(_ character: Character) {
        let utf16 = Array(String(character).utf16)
        for keyDown in [true, false] {
            guard let event = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: keyDown) else { continue }
            event.flags = []
            event.keyboardSetUnicodeString(stringLength: utf16.count, unicodeString: utf16)
            event.post(tap: .cghidEventTap)
        }
    }

    // MARK: - Character substitution

    /// Plain-keyboard replacements for characters that have no physical key on common layouts.
    private static let plainSubstitutes: [Character: String] = [
        // Space variants
        "\u{00A0}": " ", "\u{2007}": " ", "\u{2009}": " ", "\u{200A}": " ",
        "\u{202F}": " ", "\u{2002}": " ", "\u{2003}": " ",
        // Quotes and primes
        "\u{2018}": "'", "\u{2019}": "'", "\u{201A}": "'", "\u{2032}": "'",
        "\u{201C}": "\"", "\u{201D}": "\"", "\u{201E}": "\"", "\u{2033}": "\"",
        // Dashes, hyphens and minus
        "\u{2010}": "-", "\u{2011}": "-", "\u{2012}": "-", "\u{2013}": "-",
        "\u{2014}": "-", "\u{2212}": "-",
        // Ellipsis
        "\u{2026}": "...",
        // Unicode line/paragraph separators behave like Return
        "\u{2028}": "\n", "\u{2029}": "\n",
        // Invisible characters: zero-width space/joiners, byte-order mark, soft hyphen
        "\u{200B}": "", "\u{200C}": "", "\u{200D}": "", "\u{FEFF}": "", "\u{00AD}": "",
    ]

    // MARK: - Keyboard layout mapping

    /// Virtual key codes on the numeric keypad (kVK_ANSI_KeypadDecimal ... kVK_ANSI_Keypad9).
    /// Remote consoles often ignore keypad keys or translate them differently (e.g. NumLock).
    private static let keypadKeyCodes = 65...92

    /// Builds a reverse map from character to key code using the active keyboard layout.
    /// Main-keyboard keys always win over the numeric keypad (so `+` and `*` are typed as
    /// Shift+= and Shift+8, not as keypad keys). Within each group unshifted keys are
    /// preferred, and lower key codes win.
    private static func buildKeyMap() -> [Character: KeyStroke] {
        var map: [Character: KeyStroke] = [
            "\n": KeyStroke(keyCode: CGKeyCode(kVK_Return), shift: false),
            "\r": KeyStroke(keyCode: CGKeyCode(kVK_Return), shift: false),
            "\r\n": KeyStroke(keyCode: CGKeyCode(kVK_Return), shift: false),
            "\t": KeyStroke(keyCode: CGKeyCode(kVK_Tab), shift: false),
            " ": KeyStroke(keyCode: CGKeyCode(kVK_Space), shift: false),
        ]

        guard let layoutData = currentLayoutData() else { return map }
        let keyboardType = UInt32(LMGetKbdType())

        layoutData.withUnsafeBytes { (buffer: UnsafeRawBufferPointer) in
            guard let base = buffer.baseAddress else { return }
            let layout = base.assumingMemoryBound(to: UCKeyboardLayout.self)

            let passes = [(keypad: false, shift: false), (false, true), (true, false), (true, true)]
            for (keypad, shift) in passes {
                let modifierState = shift ? UInt32((shiftKey >> 8) & 0xFF) : 0
                for keyCode in 0..<128 where keypadKeyCodes.contains(keyCode) == keypad {
                    var deadKeyState: UInt32 = 0
                    var length = 0
                    var chars = [UniChar](repeating: 0, count: 4)
                    let status = UCKeyTranslate(
                        layout,
                        UInt16(keyCode),
                        UInt16(kUCKeyActionDown),
                        modifierState,
                        keyboardType,
                        OptionBits(kUCKeyTranslateNoDeadKeysBit),
                        &deadKeyState,
                        chars.count,
                        &length,
                        &chars
                    )
                    guard status == noErr, length > 0 else { continue }
                    let string = String(utf16CodeUnits: chars, count: length)
                    guard string.count == 1, let character = string.first,
                          let scalar = character.unicodeScalars.first,
                          scalar.value >= 0x20, scalar.value != 0x7F else { continue }
                    if map[character] == nil {
                        map[character] = KeyStroke(keyCode: CGKeyCode(keyCode), shift: shift)
                    }
                }
            }
        }
        return map
    }

    private static func currentLayoutData() -> Data? {
        let candidates = [
            TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
            TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
        ]
        for case let source? in candidates {
            if let pointer = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) {
                let data = Unmanaged<CFData>.fromOpaque(pointer).takeUnretainedValue()
                return data as Data
            }
        }
        return nil
    }
}
