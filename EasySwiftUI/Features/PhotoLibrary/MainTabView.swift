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
            Tab("照片", systemImage: "photo.fill", value: .photos) {
                PhotoLibraryContentView(isSelectionMode: $isSelectionMode)
            }

            Tab("智能", systemImage: "atom", value: .smartAlbums) {
                SmartAlbumView(selectedCategory: $selectedSmartCategory)
            }

            Tab("本地", systemImage: "square.stack.fill", value: .localAlbums) {
                LocalAlbumView()
            }

            Tab(value: .search, role: .search) {
                SearchView(searchText: $searchText)
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .tabViewBottomAccessory(isEnabled: selectedTab == .smartAlbums) {
                SmartAlbumCategoryPicker(selectedCategory: $selectedSmartCategory)
        }
    }
}

#Preview {
    MainTabView()
}
