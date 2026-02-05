//
//  ThingsAlbumViewModel.swift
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

/// Represents a "thing" album based on a unique Vision tag
struct ThingAlbum: Identifiable, Hashable {
    let id: String  // Tag name
    let tagName: String
    let photoCount: Int
    let photoIds: [String]
    
    /// First photo ID for loading cover image
    var coverPhotoId: String? {
        photoIds.first
    }
}

/// ViewModel for managing "Things" albums
@Observable
final class ThingsAlbumViewModel {
    private(set) var albums: [ThingAlbum] = []
    private(set) var coverImages: [String: PlatformImage] = [:]
    private(set) var isLoading = false
    
    private let imageManager = PHCachingImageManager()
    
    // MARK: - Public Methods
    
    /// Load all unique tags and their photo counts from SwiftData
    func loadAlbums(modelContext: ModelContext) {
        isLoading = true
        
        // Fetch all photo tags
        let descriptor = FetchDescriptor<PhotoTag>()
        
        do {
            let allTags = try modelContext.fetch(descriptor)
            
            // Group photos by tag name
            var tagPhotoMap: [String: [String]] = [:]
            
            for photoTag in allTags {
                for tag in photoTag.tags {
                    // Only include tags with confidence >= display threshold (75%)
                    // Pet tags have lower threshold but are already filtered in service
                    if tag.confidence >= 0.05 {  // Store threshold
                        tagPhotoMap[tag.name, default: []].append(photoTag.photoId)
                    }
                }
            }
            
            // Convert to albums, sorted by photo count
            albums = tagPhotoMap
                .map { ThingAlbum(id: $0.key, tagName: $0.key, photoCount: $0.value.count, photoIds: $0.value) }
                .sorted { $0.photoCount > $1.photoCount }
            
        } catch {
            print("Failed to fetch photo tags: \(error)")
        }
        
        isLoading = false
        
        // Load cover images
        Task {
            await loadCoverImages()
        }
    }
    
    /// Get photo IDs for a specific tag
    func getPhotoIds(for tagName: String) -> [String] {
        albums.first { $0.tagName == tagName }?.photoIds ?? []
    }
    
    // MARK: - Private Methods
    
    private func loadCoverImages() async {
        for album in albums.prefix(20) {  // Load covers for first 20 albums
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
    
    /// Load more cover images when scrolling
    func loadMoreCoverImages(startingAt index: Int) async {
        let endIndex = min(index + 20, albums.count)
        
        for i in index..<endIndex {
            let album = albums[i]
            guard coverImages[album.id] == nil,
                  let photoId = album.coverPhotoId
            else { continue }
            
            if let image = await loadThumbnail(for: photoId) {
                await MainActor.run {
                    coverImages[album.id] = image
                }
            }
        }
    }
}
