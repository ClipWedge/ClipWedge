//
//  ClipWedge.swift
//  ClipWedge
//

import SwiftUI

@main
struct ClipWedgeApp: App {
    @State private var controller = PasteController()

    var body: some Scene {
        MenuBarExtra {
            ContentView(controller: controller)
        } label: {
            // Show the custom icon when idle, and a state symbol while armed or typing.
            if controller.status == .idle {
                Image("MenuBarIcon")
            } else {
                Image(systemName: controller.statusSymbol)
            }
        }

        Settings {
            SettingsView()
        }
    }
}
