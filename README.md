<p align="center">
  <img src="assets/ClipWedge-icon-1024.png" width="128" alt="ClipWedge icon">
</p>

<p align="center"><b>Type your clipboard into any console.</b><br>
A macOS menu bar app that types out your clipboard as keystrokes, for the places where paste doesn't work.</p>

---

## Why another clipboard typer?

Remote consoles like iDRAC, iLO, IPMI/BMC web KVMs, VMware and Proxmox consoles, VNC sessions and VM installers usually can't receive a paste. That leaves you typing long passwords, keys and commands by hand.

ClipWedge works like a hardware *keyboard wedge*: it takes the text on your clipboard and sends it to the focused window one keystroke at a time, as if you typed it yourself.

Inspired by [ClickPaste](https://github.com/Collective-Software/ClickPaste) for Windows.

## Features

- **Lives in the menu bar.** No Dock icon and no main window.
- **Click to type:** choose *Click Target to Type Clipboard* from the menu bar, then click the field or console you want to type into.
- **Global hotkey:** press **⌃⌘V** to type the clipboard at the current cursor. The app consumes the shortcut, so it isn't sent to the remote session.
- **Waits for modifier release:** typing starts only after you let go of the hotkey's modifier keys, so they don't leak into the typed text.
- **Esc to stop:** cancels typing at any point, or cancels click mode before you click.
- **Multi-line support:** line breaks are sent as Return and tabs as Tab, with an extra pause after each line break.
- **Strip trailing newlines (optional):** stops a copied shell command from running by itself.
- **Adjustable timing** for slow or laggy remote sessions.
- **Privacy first:** nothing you type is logged, stored or sent anywhere.

## Requirements

- macOS 27.2 or later (the project's current deployment target)
- **Accessibility** permission, which macOS requires for any app that sends keystrokes to other apps (see [Setup](#setup))
- Xcode, if you're building from source

## Installation

### Download
 
1. Download the latest `ClipWedge-x.y.z.dmg` from [Releases](https://github.com/ClipWedge/ClipWedge/releases).
2. Open it and drag **ClipWedge** into **Applications**.
3. Launch ClipWedge from Applications, then follow [Setup](#setup).
 
Releases are signed with a Developer ID and notarized by Apple, so they open without security warnings. Each release lists a SHA-256 checksum for the DMG if you want to verify your download.

**Build from source:**

```sh
git clone https://github.com/ClipWedge/ClipWedge.git
cd ClipWedge
open ClipWedge.xcodeproj
```

Select the **ClipWedge** scheme and press **⌘R**.

## Setup

1. Launch ClipWedge. A clipboard icon appears in the menu bar.
2. Click the menu bar icon and choose **Grant Accessibility Access…**.
3. In **System Settings → Privacy & Security → Accessibility**, turn on **ClipWedge**.

Without this permission, macOS silently blocks the keystrokes and nothing gets typed.

> **Tip for developers:** each rebuild is code-signed again, and macOS can silently stop trusting the new build. If typing does nothing after a rebuild, remove the app from the Accessibility list and add it again. Signing with your Xcode Personal Team (not "Sign to Run Locally") makes this happen less often.

## Usage

### Click to type

1. Copy some text.
2. Click the menu bar icon and choose **Click Target to Type Clipboard**. The icon changes to a crosshair (◎).
3. Click inside the console, or any other text field.
4. The text is typed after a short delay. Press **Esc** to stop.

### Hotkey

1. Copy some text.
2. Put the cursor where you want the text, for example by clicking into the noVNC canvas.
3. Press **⌃⌘V**.

### Menu bar icon states

| Icon | Meaning |
| --- | --- |
| Clipboard | Idle |
| Crosshair | Waiting for you to click a target |
| Keyboard | Typing in progress |

## Settings

Open **Settings…** from the menu bar icon.

| Setting | Default | Description |
| --- | --- | --- |
| Delay between keystrokes | 20 ms | Pause after each character. Increase this if characters are dropped anywhere in the text. |
| Delay after each line break | 200 ms | Extra pause after Return. Increase this if the first characters of new lines go missing. |
| Delay after click | 300 ms | Time between your click and the start of typing, so the target can take focus. |
| Strip trailing newlines | On | Removes line breaks at the end of the clipboard text so commands aren't run automatically. |

## Troubleshooting

| Problem | What to try |
| --- | --- |
| Nothing gets typed | Check Accessibility permission (see [Setup](#setup)). Make sure the noVNC canvas has keyboard focus. |
| Characters are skipped | Raise **Delay between keystrokes** to 40–50 ms. BMC web consoles are often slow. |
| The start of each new line is missing | Raise **Delay after each line break** to 400–500 ms. |
| Wrong symbols, e.g. `1` instead of `!` | Make sure your Mac's keyboard layout matches the remote machine's layout. |
| Emoji or accented letters are missing | See [Known limitations](#known-limitations). |
| The hotkey does nothing | Another app may already use ⌃⌥⌘V. Quit that app or change the shortcut in `PasteController.swift`. |

## Known limitations

- **Characters with no key on your layout:** characters that no single key (with or without Shift) produces on your current layout, such as emoji or many accented letters, are sent as Unicode text instead. Plain VNC servers often accept them, but QEMU/Proxmox consoles usually drop them.
- **Keyboard layout:** key codes are worked out from your Mac's active keyboard layout and are interpreted using the remote machine's layout. Both should match. US layouts work best.
- **No App Sandbox:** the App Sandbox is disabled because a sandboxed app can't send keyboard events to other apps, so ClipWedge can't be distributed through the Mac App Store.
- **Fixed hotkey:** ⌃⌥⌘V can only be changed by editing `PasteController.swift`.

## Project structure

| File | Purpose |
| --- | --- |
| `ClipWedgeApp.swift` | App entry point: the menu bar icon and the Settings window |
| `ContentView.swift` | Menu bar menu contents |
| `PasteController.swift` | App state: click-to-type mode, hotkey handling, Esc to cancel, permission checks |
| `KeystrokeTyper.swift` | Maps each character to its key on the current layout and sends the key presses |
| `GlobalHotKey.swift` | Registers the system-wide hotkey through Carbon so the shortcut isn't passed on |
| `SettingsView.swift` | Settings window |

## Security

ClipWedge often handles passwords, so:

- It reads the clipboard **only** when you start typing.
- It doesn't keep a history, write logs, or store or send clipboard contents anywhere.
- The Accessibility permission is used **only** to send keystrokes.

Because it can type into any app, only grant Accessibility access to builds you trust.

## License

ClipWedge is released under the [MIT License](LICENSE).

