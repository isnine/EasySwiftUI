//
//  PhotoThumbnailView.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/28.
//

import Photos
import SwiftUI

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// A view displaying a single photo thumbnail with optional badges
struct PhotoThumbnailView: View {
    let photoItem: PhotoItem
    let size: CGSize
    var photoService: PhotoLibraryService
    var isSelectionMode: Bool = false
    var isSelected: Bool = false
    var onTap: (() -> Void)?
    
    @State private var thumbnailImage: PlatformImage?
    
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            // Thumbnail image
            Group {
                if let image = thumbnailImage {
                    Image(platformImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    Rectangle()
                        .fill(Color.gray.opacity(0.3))
                }
            }
            .frame(width: size.width, height: size.height)
            .clipped()
            
            // Selection overlay
            if isSelectionMode {
                // Dim overlay when selected
                if isSelected {
                    Color.black.opacity(0.3)
                }
                
                // Selection checkmark
                VStack {
                    HStack {
                        Spacer()
                        ZStack {
                            if isSelected {
                                Circle()
                                    .fill(.blue)
                                    .frame(width: 24, height: 24)
                                Image(systemName: "checkmark")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(.white)
                            } else {
                                Circle()
                                    .strokeBorder(.white, lineWidth: 2)
                                    .frame(width: 24, height: 24)
                                    .shadow(color: .black.opacity(0.3), radius: 2, x: 0, y: 1)
                            }
                        }
                        .padding(6)
                    }
                    Spacer()
                }
            }
            
            // Badges overlay (only show when not in selection mode)
            if !isSelectionMode && (photoItem.isFavorite || photoItem.isShared) {
                HStack(spacing: 4) {
                    if photoItem.isFavorite {
                        Image(systemName: "heart.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(.white)
                    }
                    if photoItem.isShared {
                        Image(systemName: "person.2.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(.white)
                    }
                }
                .padding(4)
                .background(.ultraThinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .padding(4)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            onTap?()
        }
        .animation(.easeInOut(duration: 0.2), value: isSelected)
        .task {
            await loadThumbnail()
        }
    }
    
    @Environment(\.displayScale) private var displayScale
    
    private func loadThumbnail() async {
        let scaledSize = CGSize(
            width: size.width * displayScale,
            height: size.height * displayScale
        )
        thumbnailImage = await photoService.loadThumbnail(for: photoItem.asset, targetSize: scaledSize)
    }
}

#Preview {
    PhotoThumbnailView(
        photoItem: PhotoItem(asset: PHAsset()),
        size: CGSize(width: 100, height: 100),
        photoService: PhotoLibraryService()
    )
}
