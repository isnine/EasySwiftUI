//
//  AlbumPhotoListView.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/29.
//

import Photos
import SwiftUI

/// A view displaying photos within an album, reusing PhotoGridView component
/// Used for both Smart Album and Local Album detail pages
struct AlbumPhotoListView: View {
    let title: String
    let photoIds: [String]?
    let assetCollection: PHAssetCollection?
    
    @State private var photoService = PhotoLibraryService()
    @State private var photoItems: [PhotoItem] = []
    @State private var isLoading = true
    @State private var selectedItems: Set<String> = []
    
    /// Initialize with photo IDs (for Smart Albums)
    init(title: String, photoIds: [String]) {
        self.title = title
        self.photoIds = photoIds
        self.assetCollection = nil
    }
    
    /// Initialize with asset collection (for Local Albums)
    init(title: String, assetCollection: PHAssetCollection) {
        self.title = title
        self.photoIds = nil
        self.assetCollection = assetCollection
    }
    
    var body: some View {
        Group {
            if isLoading {
                ProgressView()
                    .scaleEffect(1.5)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if photoItems.isEmpty {
                ContentUnavailableView(
                    "No Photos",
                    systemImage: "photo.on.rectangle.angled",
                    description: Text("No photos in this album")
                )
            } else {
                PhotoGridView(
                    photoItems: photoItems,
                    photoService: photoService,
                    isSelectionMode: false,
                    selectedItems: $selectedItems
                )
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.large)
        .task {
            await loadPhotos()
        }
    }
    
    // MARK: - Private Methods
    
    private func loadPhotos() async {
        isLoading = true
        
        if let photoIds = photoIds {
            // Load from photo IDs (Smart Albums)
            await loadPhotosFromIds(photoIds)
        } else if let collection = assetCollection {
            // Load from asset collection (Local Albums)
            await loadPhotosFromCollection(collection)
        }
        
        isLoading = false
    }
    
    private func loadPhotosFromIds(_ ids: [String]) async {
        let fetchResult = PHAsset.fetchAssets(
            withLocalIdentifiers: ids,
            options: nil
        )
        
        var items: [PhotoItem] = []
        fetchResult.enumerateObjects { asset, _, _ in
            items.append(PhotoItem(asset: asset))
        }
        
        // Sort by creation date (newest first)
        items.sort { first, second in
            guard let date1 = first.asset.creationDate,
                  let date2 = second.asset.creationDate else {
                return false
            }
            return date1 > date2
        }
        
        await MainActor.run {
            self.photoItems = items
        }
    }
    
    private func loadPhotosFromCollection(_ collection: PHAssetCollection) async {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        options.predicate = NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)
        
        let fetchResult = PHAsset.fetchAssets(in: collection, options: options)
        
        var items: [PhotoItem] = []
        fetchResult.enumerateObjects { asset, _, _ in
            items.append(PhotoItem(asset: asset))
        }
        
        await MainActor.run {
            self.photoItems = items
        }
    }
}

#Preview("With Photo IDs") {
    NavigationStack {
        AlbumPhotoListView(title: "Pets", photoIds: [])
    }
}

#Preview("With Asset Collection") {
    NavigationStack {
        AlbumPhotoListView(title: "Camera Roll", assetCollection: PHAssetCollection())
    }
}
