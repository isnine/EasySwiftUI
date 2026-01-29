//
//  LocalAlbumService.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/29.
//

import Photos
import SwiftUI

/// Service for managing local photo albums
@Observable
final class LocalAlbumService {
    private(set) var authorizationStatus: PHAuthorizationStatus = .notDetermined
    private(set) var albums: [LocalAlbum] = []
    private(set) var isLoading = false
    private(set) var coverImages: [String: UIImage] = [:]
    
    private let imageManager = PHCachingImageManager()
    
    init() {
        checkAuthorizationStatus()
    }
    
    /// Check current authorization status
    func checkAuthorizationStatus() {
        authorizationStatus = PHPhotoLibrary.authorizationStatus(for: .readWrite)
    }
    
    /// Request photo library access
    func requestAuthorization() async {
        let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        await MainActor.run {
            self.authorizationStatus = status
            if status == .authorized || status == .limited {
                self.fetchAlbums()
            }
        }
    }
    
    /// Fetch all user-created albums from the library
    func fetchAlbums() {
        isLoading = true
        albums = []
        
        // Fetch user-created albums
        let userAlbums = PHAssetCollection.fetchAssetCollections(
            with: .album,
            subtype: .any,
            options: nil
        )
        
        var fetchedAlbums: [LocalAlbum] = []
        
        userAlbums.enumerateObjects { collection, _, _ in
            let album = LocalAlbum(assetCollection: collection)
            // Only add albums that have photos
            if album.photoCount > 0 {
                fetchedAlbums.append(album)
            }
        }
        
        // Sort by photo count (descending)
        albums = fetchedAlbums.sorted { $0.photoCount > $1.photoCount }
        isLoading = false
        
        // Load cover images
        Task {
            await loadCoverImages()
        }
    }
    
    /// Load cover images for all albums
    private func loadCoverImages() async {
        for album in albums {
            guard let keyAsset = album.keyAsset else { continue }
            
            if let image = await loadThumbnail(for: keyAsset) {
                await MainActor.run {
                    coverImages[album.id] = image
                }
            }
        }
    }
    
    /// Load a thumbnail image for a specific asset
    func loadThumbnail(for asset: PHAsset) async -> UIImage? {
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.resizeMode = .exact
        options.isNetworkAccessAllowed = true
        options.isSynchronous = false
        
        let targetSize = CGSize(width: 400, height: 400)
        
        return await withCheckedContinuation { continuation in
            var hasResumed = false
            imageManager.requestImage(
                for: asset,
                targetSize: targetSize,
                contentMode: .aspectFill,
                options: options
            ) { image, info in
                let isDegraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
                guard !hasResumed, !isDegraded else { return }
                hasResumed = true
                continuation.resume(returning: image)
            }
        }
    }
}
