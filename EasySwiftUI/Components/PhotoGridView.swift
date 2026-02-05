//
//  PhotoGridView.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/28.
//

import Photos
import SwiftUI

/// A responsive grid view for displaying photo thumbnails
/// This is a reusable component for both PhotoLibrary tab and Album detail pages
struct PhotoGridView: View {
    let photoItems: [PhotoItem]
    var photoService: PhotoLibraryService
    var isSelectionMode: Bool = false
    @Binding var selectedItems: Set<String>
    
    /// Optional callback when selection changes
    var onSelectionChange: ((Set<String>) -> Void)?
    
    @State private var selectedPhotoIndex: Int?
    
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
                    ForEach(Array(photoItems.enumerated()), id: \.element.id) { index, photoItem in
                        PhotoThumbnailView(
                            photoItem: photoItem,
                            size: itemSize,
                            photoService: photoService,
                            isSelectionMode: isSelectionMode,
                            isSelected: selectedItems.contains(photoItem.id),
                            onTap: {
                                if isSelectionMode {
                                    toggleSelection(for: photoItem.id)
                                } else {
                                    selectedPhotoIndex = index
                                }
                            }
                        )
                        .aspectRatio(1, contentMode: .fill)
                    }
                }
                .padding(.bottom, isSelectionMode ? 80 : 0)
            }
        }
        .fullScreenCoverOrSheet(item: $selectedPhotoIndex) { index in
            PhotoDetailView(
                photoItems: photoItems,
                initialIndex: index
            )
        }
        .transaction { transaction in
            transaction.disablesAnimations = true
        }
    }
    
    private func toggleSelection(for id: String) {
        if selectedItems.contains(id) {
            selectedItems.remove(id)
        } else {
            selectedItems.insert(id)
        }
        onSelectionChange?(selectedItems)
    }
}

// Make Int conform to Identifiable for fullScreenCover
extension Int: @retroactive Identifiable {
    public var id: Int { self }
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
