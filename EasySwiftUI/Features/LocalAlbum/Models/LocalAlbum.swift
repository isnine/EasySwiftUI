//
//  LocalAlbum.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/29.
//

import Photos
import Foundation

/// Represents a local photo album from the user's photo library
struct LocalAlbum: Identifiable, Hashable {
    let id: String
    let title: String
    let photoCount: Int
    let assetCollection: PHAssetCollection
    
    /// The first asset in the album for cover image
    var keyAsset: PHAsset? {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        options.fetchLimit = 1
        
        let assets = PHAsset.fetchAssets(in: assetCollection, options: options)
        return assets.firstObject
    }
    
    init(assetCollection: PHAssetCollection) {
        self.id = assetCollection.localIdentifier
        self.title = assetCollection.localizedTitle ?? "Unnamed Album"
        self.assetCollection = assetCollection
        
        // Count photos in the album
        let assets = PHAsset.fetchAssets(in: assetCollection, options: nil)
        self.photoCount = assets.count
    }
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
    
    static func == (lhs: LocalAlbum, rhs: LocalAlbum) -> Bool {
        lhs.id == rhs.id
    }
}
