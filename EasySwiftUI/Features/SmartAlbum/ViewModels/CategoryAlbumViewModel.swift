//
//  CategoryAlbumViewModel.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/29.
//

import Foundation
import Photos
import SwiftData
import SwiftUI

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Represents a category album (one of the 8 major categories)
struct CategoryAlbum: Identifiable, Hashable {
    let id: String  // Category rawValue
    let category: RecognitionCategory
    let photoCount: Int
    let photoIds: [String]
    
    var displayName: String { category.displayName }
    var icon: String { category.icon }
    
    /// First photo ID for loading cover image
    var coverPhotoId: String? {
        photoIds.first
    }
}

/// ViewModel for managing "Category" albums
@Observable
final class CategoryAlbumViewModel {
    private(set) var albums: [CategoryAlbum] = []
    private(set) var coverImages: [String: PlatformImage] = [:]
    private(set) var isLoading = false
    
    private let imageManager = PHCachingImageManager()
    
    // MARK: - Public Methods
    
    /// Load all categories and their photo counts from SwiftData
    func loadAlbums(modelContext: ModelContext) {
        isLoading = true
        
        // Fetch all photo tags
        let descriptor = FetchDescriptor<PhotoTag>()
        
        do {
            let allTags = try modelContext.fetch(descriptor)
            
            // Group photos by category
            var categoryPhotoMap: [RecognitionCategory: [String]] = [:]
            
            for photoTag in allTags {
                for categoryId in photoTag.categories {
                    if let category = RecognitionCategory(rawValue: categoryId) {
                        categoryPhotoMap[category, default: []].append(photoTag.photoId)
                    }
                }
            }
            
            // Convert to albums, only include non-empty categories
            // Sort by priority (pets first, then people, etc.)
            albums = categoryPhotoMap
                .filter { $0.value.count > 0 }  // Only show non-empty categories
                .map { CategoryAlbum(
                    id: $0.key.rawValue,
                    category: $0.key,
                    photoCount: $0.value.count,
                    photoIds: $0.value
                )}
                .sorted { $0.category.priority > $1.category.priority }
            
        } catch {
            print("Failed to fetch photo tags: \(error)")
        }
        
        isLoading = false
        
        // Load cover images
        Task {
            await loadCoverImages()
        }
    }
    
    /// Get photo IDs for a specific category
    func getPhotoIds(for category: RecognitionCategory) -> [String] {
        albums.first { $0.category == category }?.photoIds ?? []
    }
    
    // MARK: - Private Methods
    
    private func loadCoverImages() async {
        for album in albums {
            guard let photoId = album.coverPhotoId else { continue }
            
            if let image = await loadThumbnail(for: photoId) {
                await MainActor.run {
                    coverImages[album.id] = image
                }
            }
        }
    }
    
    private func loadThumbnail(for photoId: String) async -> PlatformImage? {
        let fetchResult = PHAsset.fetchAssets(
            withLocalIdentifiers: [photoId],
            options: nil
        )
        
        guard let asset = fetchResult.firstObject else { return nil }
        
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
