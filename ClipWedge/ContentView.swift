//
//  ContentView.swift
//  ClipWedge
//

import SwiftUI

/// Contents of the menu bar menu.
struct ContentView: View {
    let controller: PasteController
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        if !controller.isTrusted {
            Button("Grant Accessibility Access…") {
                controller.requestAccessibility()
            }
            Divider()
        }

        switch controller.status {
        case .idle:
            Button("Click Target to Type Clipboard") {
                controller.armClickToType()
            }
            Text("Or press \(PasteController.hotKeyDescription) to type at the cursor")
        case .waitingForClick:
            Text("Click the field to type into…")
            Button("Cancel (Esc)") { controller.cancel() }
        case .typing:
            Text("Typing…")
            Button("Stop (Esc)") { controller.cancel() }
        }

        Divider()

        Button("Settings…") {
            NSApp.activate()
            openSettings()
        }
        .keyboardShortcut(",")

        Button("Quit ClipWedge") {
            NSApp.terminate(nil)
        }
        .keyboardShortcut("q")
    }
}
