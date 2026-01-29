//
//  MainTabView.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/28.
//

import SwiftUI

/// Main tab selection enum
enum MainTab: Hashable {
    case photos
    case smart
    case search
}

/// Main tab view using iOS 18+ TabView with Tab API
struct MainTabView: View {
    @State private var selectedTab: MainTab = .photos
    @State private var searchText: String = ""
    @State private var isSelectionMode: Bool = false
    
    var body: some View {
        TabView(selection: $selectedTab) {
            // Photos tab with custom content
            Tab("照片", systemImage: "photo.fill", value: .photos) {
                PhotoLibraryContentView(isSelectionMode: $isSelectionMode)
            }


            Tab("智能", systemImage: "square.stack.fill", value: .smart) {
                Text("智能相册内容待实现")
            }

            // Search tab with role
            Tab(value: .search, role: .search) {
                SearchView(searchText: $searchText)
            }
        }
        .tabViewStyle(.sidebarAdaptable)
    }
}

#Preview {
    MainTabView()
}
