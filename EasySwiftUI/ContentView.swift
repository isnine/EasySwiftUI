//
//  ContentView.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/28.
//

import SwiftUI

struct ContentView: View {
    var body: some View {
        MainTabView()
            .checkPhotoPermissionOnActive()
    }
}

#Preview {
    ContentView()
}
