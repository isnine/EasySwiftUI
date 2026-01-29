//
//  PhotoDetail.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/29.
//

import CoreLocation
import Photos

/// Represents detailed information about a photo
struct PhotoDetail: Identifiable, Hashable {
    let id: String
    let asset: PHAsset
    
    var creationDate: Date? {
        asset.creationDate
    }
    
    var location: CLLocation? {
        asset.location
    }
    
    var isFavorite: Bool {
        asset.isFavorite
    }
    
    var mediaType: PHAssetMediaType {
        asset.mediaType
    }
    
    var pixelWidth: Int {
        asset.pixelWidth
    }
    
    var pixelHeight: Int {
        asset.pixelHeight
    }
    
    /// Check if the photo contains detected faces/people
    var containsPeople: Bool {
        // This would require face detection or People album check
        // For now, we'll use a placeholder
        false
    }
    
    init(asset: PHAsset) {
        self.id = asset.localIdentifier
        self.asset = asset
    }
    
    init(from photoItem: PhotoItem) {
        self.id = photoItem.id
        self.asset = photoItem.asset
    }
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
    
    static func == (lhs: PhotoDetail, rhs: PhotoDetail) -> Bool {
        lhs.id == rhs.id
    }
}
