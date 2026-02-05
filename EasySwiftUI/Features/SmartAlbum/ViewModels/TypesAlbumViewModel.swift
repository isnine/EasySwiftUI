//
//  TypesAlbumViewModel.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/29.
//

import Foundation
import Photos
import SwiftUI

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Represents a system smart album type (e.g., Screenshots, Favorites, Live Photos)
struct TypeAlbum: Identifiable, Hashable {
    let id: String  // Subtype rawValue as string
    let subtype: PHAssetCollectionSubtype
    let name: String
    let icon: String
    let photoCount: Int
    let photoIds: [String]
    
    /// First photo ID for loading cover image
    var coverPhotoId: String? {
        photoIds.first
    }
}

/// Definition of supported system smart album types
private struct TypeAlbumDefinition {
    let subtype: PHAssetCollectionSubtype
    let nameKey: String
    let icon: String
    let comment: String
    
    /// All supported type album definitions
    static let all: [TypeAlbumDefinition] = [
        TypeAlbumDefinition(
            subtype: .smartAlbumFavorites,
            nameKey: "Favorites",
            icon: "heart.fill",
            comment: "Favorites album name"
        ),
        TypeAlbumDefinition(
            subtype: .smartAlbumScreenshots,
            nameKey: "Screenshots",
            icon: "camera.viewfinder",
            comment: "Screenshots album name"
        ),
        TypeAlbumDefinition(
            subtype: .smartAlbumLivePhotos,
            nameKey: "Live Photos",
            icon: "livephoto",
            comment: "Live Photos album name"
        ),
        TypeAlbumDefinition(
            subtype: .smartAlbumPanoramas,
            nameKey: "Panoramas",
            icon: "pano.fill",
            comment: "Panoramas album name"
        ),
        TypeAlbumDefinition(
            subtype: .smartAlbumVideos,
            nameKey: "Videos",
            icon: "video.fill",
            comment: "Videos album name"
        ),
        TypeAlbumDefinition(
            subtype: .smartAlbumSelfPortraits,
            nameKey: "Selfies",
            icon: "person.crop.square",
            comment: "Self Portraits album name"
        ),
        TypeAlbumDefinition(
            subtype: .smartAlbumBursts,
            nameKey: "Bursts",
            icon: "square.stack.3d.down.right.fill",
            comment: "Bursts album name"
        ),
        TypeAlbumDefinition(
            subtype: .smartAlbumDepthEffect,
            nameKey: "Portrait",
            icon: "cube",
            comment: "Portrait mode photos album name"
        ),
        TypeAlbumDefinition(
            subtype: .smartAlbumRAW,
            nameKey: "RAW",
            icon: "camera.aperture",
            comment: "RAW photos album name"
        ),
        TypeAlbumDefinition(
            subtype: .smartAlbumSlomoVideos,
            nameKey: "Slo-mo",
            icon: "slowmo",
            comment: "Slomo Videos album name"
        ),
        TypeAlbumDefinition(
            subtype: .smartAlbumTimelapses,
            nameKey: "Time-lapse",
            icon: "timelapse",
            comment: "Timelapses album name"
        ),
        TypeAlbumDefinition(
            subtype: .smartAlbumAnimated,
            nameKey: "Animated",
            icon: "photo.stack",
            comment: "Animated Photos album name"
        ),
        TypeAlbumDefinition(
            subtype: .smartAlbumCinematic,
            nameKey: "Cinematic",
            icon: "video.badge.waveform.fill",
            comment: "Cinematic album name"
        ),
        TypeAlbumDefinition(
            subtype: .smartAlbumLongExposures,
            nameKey: "Long Exposure",
            icon: "moon.stars.fill",
            comment: "Long Exposures album name"
        ),
        TypeAlbumDefinition(
            subtype: .smartAlbumRecentlyAdded,
            nameKey: "Recently Added",
            icon: "clock.fill",
            comment: "Recently Added album name"
        )
    ]
    
    /// iOS 18+ spatial photos definition
    @available(iOS 18, *)
    static let spatial = TypeAlbumDefinition(
        subtype: .smartAlbumSpatial,
        nameKey: "Spatial",
        icon: "visionpro.fill",
        comment: "Spatial Photos album name"
    )
}

/// ViewModel for managing "Types" albums based on PHAssetCollectionSubtype
@Observable
final class TypesAlbumViewModel {
    private(set) var albums: [TypeAlbum] = []
    private(set) var coverImages: [String: PlatformImage] = [:]
    private(set) var isLoading = false
    
    private let imageManager = PHCachingImageManager()
    
    // MARK: - Public Methods
    
    /// Load all system smart albums that have photos
    func loadAlbums() {
        isLoading = true
        
        var loadedAlbums: [TypeAlbum] = []
        
        // Process all defined types
        for definition in TypeAlbumDefinition.all {
            if let album = createAlbum(from: definition) {
                loadedAlbums.append(album)
            }
        }
        
        // iOS 18+ spatial photos
        if #available(iOS 18, *) {
            if let album = createAlbum(from: TypeAlbumDefinition.spatial) {
                loadedAlbums.append(album)
            }
        }
        
        // Sort by photo count (most photos first)
        albums = loadedAlbums.sorted { $0.photoCount > $1.photoCount }
        
        isLoading = false
        
        // Load cover images
        Task {
            await loadCoverImages()
        }
    }
    
    /// Get photo IDs for a specific album
    func getPhotoIds(for albumId: String) -> [String] {
        albums.first { $0.id == albumId }?.photoIds ?? []
    }
    
    // MARK: - Private Methods
    
    /// Create a TypeAlbum from a definition if it contains photos
    private func createAlbum(from definition: TypeAlbumDefinition) -> TypeAlbum? {
        let photoIds = fetchAssetIdentifiers(for: definition.subtype)
        
        // Only return album if it has photos
        guard !photoIds.isEmpty else { return nil }
        
        let name = NSLocalizedString(definition.nameKey, comment: definition.comment)
        
        return TypeAlbum(
            id: "\(definition.subtype.rawValue)",
            subtype: definition.subtype,
            name: name,
            icon: definition.icon,
            photoCount: photoIds.count,
            photoIds: photoIds
        )
    }
    
    /// Fetch all asset local identifiers for a given smart album subtype
    private func fetchAssetIdentifiers(for subtype: PHAssetCollectionSubtype) -> [String] {
        var identifiers: [String] = []
        
        // Fetch smart album collections of the given subtype
        let collections = PHAssetCollection.fetchAssetCollections(
            with: .smartAlbum,
            subtype: subtype,
            options: nil
        )
        
        // Fetch options: include both images and videos
        let fetchOptions = PHFetchOptions()
        fetchOptions.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        
        // Enumerate through collections and assets
        collections.enumerateObjects { collection, _, _ in
            let assets = PHAsset.fetchAssets(in: collection, options: fetchOptions)
            assets.enumerateObjects { asset, _, _ in
                identifiers.append(asset.localIdentifier)
            }
        }
        
        return identifiers
    }
    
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
