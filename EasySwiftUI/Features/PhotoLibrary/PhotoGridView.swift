//
//  PhotoGridView.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/28.
//

import SwiftUI

/// A responsive grid view for displaying photo thumbnails
struct PhotoGridView: View {
    let photoItems: [PhotoItem]
    var photoService: PhotoLibraryService
    var isSelectionMode: Bool = false
    @Binding var selectedItems: Set<String>
    
    private let spacing: CGFloat = 2
    private let columnCount: Int = 4
    
    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: spacing), count: columnCount)
    }
    
    var body: some View {
        GeometryReader { geometry in
            let itemWidth = (geometry.size.width - CGFloat(columnCount - 1) * spacing) / CGFloat(columnCount)
            let itemSize = CGSize(width: itemWidth, height: itemWidth)
            
            ScrollView {
                LazyVGrid(columns: columns, spacing: spacing) {
                    ForEach(photoItems) { photoItem in
                        PhotoThumbnailView(
                            photoItem: photoItem,
                            size: itemSize,
                            photoService: photoService,
                            isSelectionMode: isSelectionMode,
                            isSelected: selectedItems.contains(photoItem.id),
                            onTap: {
                                if isSelectionMode {
                                    toggleSelection(for: photoItem.id)
                                }
                            }
                        )
                        .aspectRatio(1, contentMode: .fill)
                    }
                }
                .padding(.bottom, isSelectionMode ? 80 : 0)
            }
        }
    }
    
    private func toggleSelection(for id: String) {
        if selectedItems.contains(id) {
            selectedItems.remove(id)
        } else {
            selectedItems.insert(id)
        }
    }
}

#Preview {
    @Previewable @State var selectedItems: Set<String> = []
    PhotoGridView(
        photoItems: [],
        photoService: PhotoLibraryService(),
        isSelectionMode: false,
        selectedItems: $selectedItems
    )
}
