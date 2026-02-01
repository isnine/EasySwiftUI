//
//  EasySwiftUIApp.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/28.
//

import SwiftData
import SwiftUI

@main
struct EasySwiftUIApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: [
            PhotoTag.self,
            LocationData.self,
            PhotoLocationIndex.self
        ])
    }
}
