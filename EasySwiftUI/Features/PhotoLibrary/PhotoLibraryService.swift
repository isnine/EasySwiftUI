//
//  PhotoLibraryService.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/28.
//

import Photos
import SwiftUI
import UIKit

/// Time segment for grouping photos
enum TimeSegment: String, CaseIterable, Identifiable {
    case years = "Years"
    case months = "Months"
    case all = "All"
    
    var id: String { rawValue }
}

/// Represents a photo asset with its metadata
struct PhotoItem: Identifiable, Hashable {
    let id: String
    let asset: PHAsset
    let isFavorite: Bool
    let isShared: Bool
    
    init(asset: PHAsset) {
        self.id = asset.localIdentifier
        self.asset = asset
        self.isFavorite = asset.isFavorite
        self.isShared = asset.sourceType == .typeCloudShared
    }
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
    
    static func == (lhs: PhotoItem, rhs: PhotoItem) -> Bool {
        lhs.id == rhs.id
    }
}

/// Service for managing photo library access and data
@Observable
final class PhotoLibraryService {
    private(set) var authorizationStatus: PHAuthorizationStatus = .notDetermined
    private(set) var photoItems: [PhotoItem] = []
    private(set) var isLoading = false
    
    private let imageManager = PHCachingImageManager()
    private var fetchResult: PHFetchResult<PHAsset>?
    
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
                self.fetchAllPhotos()
            }
        }
    }
    
    /// Fetch all photos from the library
    func fetchAllPhotos() {
        isLoading = true
        
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        options.includeHiddenAssets = false
        
        fetchResult = PHAsset.fetchAssets(with: .image, options: options)
        
        guard let fetchResult else {
            isLoading = false
            return
        }
        
        var items: [PhotoItem] = []
        fetchResult.enumerateObjects { asset, _, _ in
            items.append(PhotoItem(asset: asset))
        }
        
        photoItems = items
        isLoading = false
    }
    
    /// Load thumbnail for a specific asset
    func loadThumbnail(for asset: PHAsset, targetSize: CGSize) async -> UIImage? {
        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true
        options.isSynchronous = false
        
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
    
    /// Start caching images for visible assets
    func startCaching(assets: [PHAsset], targetSize: CGSize) {
        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic
        
        imageManager.startCachingImages(
            for: assets,
            targetSize: targetSize,
            contentMode: .aspectFill,
            options: options
        )
    }
    
    /// Stop caching images for assets that are no longer visible
    func stopCaching(assets: [PHAsset], targetSize: CGSize) {
        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic
        
        imageManager.stopCachingImages(
            for: assets,
            targetSize: targetSize,
            contentMode: .aspectFill,
            options: options
        )
    }
    
    /// Stop all caching
    func stopAllCaching() {
        imageManager.stopCachingImagesForAllAssets()
    }
}
