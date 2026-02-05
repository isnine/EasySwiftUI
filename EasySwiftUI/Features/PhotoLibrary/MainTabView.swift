//
//  MainTabView.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/28.
//

import SwiftUI

enum SelectedTab: Hashable {
    case photos
    case smartAlbums
    case localAlbums
    case search
}
/// Main tab view using iOS 18+ TabView with Tab API
struct MainTabView: View {
    @State private var searchText: String = ""
    @State private var isSelectionMode: Bool = false
    @State private var selectedSmartCategory: SmartAlbumCategory = .category
    @State private var selectedTab: SelectedTab = .photos

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("Photos", systemImage: "photo.fill", value: .photos) {
                PhotoLibraryContentView(isSelectionMode: $isSelectionMode)
            }

            Tab("Smart", systemImage: "sparkles", value: .smartAlbums) {
                SmartAlbumView(selectedCategory: $selectedSmartCategory)
            }

            Tab("Local", systemImage: "square.stack.fill", value: .localAlbums) {
                LocalAlbumView()
            }

            Tab(value: .search, role: .search) {
                SearchView(searchText: $searchText)
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .searchable(text: $searchText)
        #if os(iOS)
        .defaultAdaptableTabBarPlacement(.sidebar)
        .tabBarMinimizeBehavior(.onScrollDown)
        .tabViewBottomAccessory(isEnabled: selectedTab == .smartAlbums) {
                SmartAlbumCategoryPicker(selectedCategory: $selectedSmartCategory)
        }
        #endif
    }
}

#Preview {
    MainTabView()
}
