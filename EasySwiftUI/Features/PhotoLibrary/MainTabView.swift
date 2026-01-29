//
//  MainTabView.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/28.
//

import SwiftUI

/// Main tab view using iOS 18+ TabView with Tab API
struct MainTabView: View {
    @State private var searchText: String = ""
    @State private var isSelectionMode: Bool = false
    @State private var selectedSmartCategory: SmartAlbumCategory = .category
    
    var body: some View {
        TabView {
            Tab("照片", systemImage: "photo.fill") {
                PhotoLibraryContentView(isSelectionMode: $isSelectionMode)
            }

            Tab("智能", systemImage: "atom") {
                SmartAlbumView(selectedCategory: $selectedSmartCategory)
            }

            Tab("本地", systemImage: "square.stack.fill") {
                LocalAlbumView()
            }

            Tab(role: .search) {
                SearchView(searchText: $searchText)
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .tabViewBottomAccessory {
            SmartAlbumCategoryPicker(selectedCategory: $selectedSmartCategory)
        }
    }
}

#Preview {
    MainTabView()
}
