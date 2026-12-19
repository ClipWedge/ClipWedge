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
            Image("MenuBarIcon")
        }

        Settings {
            SettingsView()
        }
    }
}
