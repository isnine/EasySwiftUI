//
//  SmartAlbumCard.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/29.
//

import Photos
import SwiftUI

/// A card view displaying a smart album with cover image, title, and photo count
struct SmartAlbumCard: View {
    let album: SmartAlbum
    let coverImage: UIImage?
    
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            // Cover image
            coverImageView
            
            // Bottom gradient overlay
            LinearGradient(
                colors: [.clear, .black.opacity(0.6)],
                startPoint: .center,
                endPoint: .bottom
            )
            
            // Title and count labels
            VStack(alignment: .leading, spacing: 2) {
                Text(album.title)
                    .font(.headline)
                    .foregroundStyle(.white)
                
                Text("\(album.photoCount) 张照片")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.8))
            }
            .padding(12)
        }
        .aspectRatio(1, contentMode: .fill)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
    
    // MARK: - Subviews
    
    @ViewBuilder
    private var coverImageView: some View {
        if let image = coverImage {
            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: .fill)
        } else {
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [.gray.opacity(0.3), .gray.opacity(0.5)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay {
                    Image(systemName: "photo.on.rectangle")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                }
        }
    }
}

#Preview {
    LazyVGrid(columns: [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ], spacing: 12) {
        SmartAlbumCard(album: SmartAlbum.mockAlbums[0], coverImage: nil)
        SmartAlbumCard(album: SmartAlbum.mockAlbums[1], coverImage: nil)
    }
    .padding()
}
