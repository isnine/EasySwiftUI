//
//  SmartAlbumView.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/29.
//

import Photos
import SwiftUI

/// Main view displaying smart albums in a 2-column grid layout
struct SmartAlbumView: View {
    @Binding var selectedCategory: SmartAlbumCategory
    @State private var albums: [SmartAlbum] = SmartAlbum.mockAlbums
    @State private var coverImages: [UUID: UIImage] = [:]
    @State private var isLoading = false
    
    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]
    
    private let imageManager = PHCachingImageManager()
    
    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(filteredAlbums) { album in
                        SmartAlbumCard(
                            album: album,
                            coverImage: coverImages[album.id]
                        )
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .scrollTargetLayout()
            }

            .navigationTitle("智能")
            .background(Color(.systemGroupedBackground))
            .task {
                await loadCoverImages()
            }
        }
    }
    
    // MARK: - Computed Properties
    
    /// Filter albums based on selected category
    private var filteredAlbums: [SmartAlbum] {
        // For now, return all albums
        // TODO: Implement actual filtering based on category
        albums
    }
    
    // MARK: - Private Methods
    
    /// Load cover images from photo library for each album
    private func loadCoverImages() async {
        // Check authorization
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        guard status == .authorized || status == .limited else {
            return
        }
        
        // Fetch photos from library
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        options.fetchLimit = albums.count
        
        let fetchResult = PHAsset.fetchAssets(with: .image, options: options)
        
        // Load thumbnails for each album
        for (index, album) in albums.enumerated() {
            guard index < fetchResult.count else { break }
            
            let asset = fetchResult.object(at: index)
            if let image = await loadThumbnail(for: asset) {
                await MainActor.run {
                    coverImages[album.id] = image
                }
            }
        }
    }
    
    /// Load a thumbnail image for a specific asset
    private func loadThumbnail(for asset: PHAsset) async -> UIImage? {
        await withCheckedContinuation { continuation in
            let options = PHImageRequestOptions()
            options.deliveryMode = .highQualityFormat
            options.resizeMode = .exact
            options.isNetworkAccessAllowed = true
            
            let targetSize = CGSize(width: 400, height: 400)
            
            imageManager.requestImage(
                for: asset,
                targetSize: targetSize,
                contentMode: .aspectFill,
                options: options
            ) { image, _ in
                continuation.resume(returning: image)
            }
        }
    }
}

#Preview {
    @Previewable @State var category: SmartAlbumCategory = .category
    SmartAlbumView(selectedCategory: $category)
}
