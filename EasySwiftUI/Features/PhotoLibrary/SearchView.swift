//
//  SearchView.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/28.
//

import SwiftUI

/// Search view for photo library
struct SearchView: View {
    @Binding var searchText: String
    
    var body: some View {
        NavigationStack {
            Group {
                if searchText.isEmpty {
                    ContentUnavailableView(
                        "搜索照片",
                        systemImage: "magnifyingglass",
                        description: Text("输入关键词搜索您的照片")
                    )
                } else {
                    // TODO: Implement search results
                    ContentUnavailableView(
                        "无结果",
                        systemImage: "photo.on.rectangle.angled",
                        description: Text("没有找到匹配 \"\(searchText)\" 的照片")
                    )
                }
            }
            .navigationTitle("搜索")
        }
    }
}

#Preview {
    SearchView(searchText: .constant(""))
}
