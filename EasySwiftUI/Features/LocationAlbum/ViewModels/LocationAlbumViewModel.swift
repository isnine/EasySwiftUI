//
//  LocationAlbumViewModel.swift
//  EasySwiftUI
//
//  Created by Zander on 2026/02/01.
//

import Foundation
import Photos
import SwiftData
import SwiftUI

/// Represents a location-based photo album (city level)
struct LocationAlbum: Identifiable, Hashable {
    let id: String          // City name as unique identifier
    let name: String        // Display name
    let photoCount: Int     // Number of photos
    let photoIds: [String]  // Photo identifiers
    var latitude: Double?   // Representative coordinate for map display
    var longitude: Double?
    
    /// First photo ID for cover image
    var coverPhotoId: String? {
        photoIds.first
    }
    
    /// System icon for location albums
    var icon: String {
        "mappin.circle.fill"
    }
}

/// ViewModel for managing location-based photo albums
@Observable
final class LocationAlbumViewModel {
    private(set) var albums: [LocationAlbum] = []
    private(set) var isLoading = false
    
    private let imageManager = PHCachingImageManager()
    
    // MARK: - Public Methods
    
    /// Load all location albums from SwiftData
    func loadAlbums(modelContext: ModelContext) {
        isLoading = true
        
        // Fetch all completed photo location indexes
        // Using Int for predicate comparison (geocodeStatusRaw is Int)
        let completedStatus = GeocodeStatus.completed.rawValue
        var descriptor = FetchDescriptor<PhotoLocationIndex>(
            predicate: #Predicate { $0.geocodeStatusRaw == completedStatus && $0.locationName != nil }
        )
        descriptor.sortBy = [SortDescriptor(\.processedAt, order: .reverse)]
        
        do {
            let allIndexes = try modelContext.fetch(descriptor)
            
            // Group photos by location name (city)
            var locationPhotoMap: [String: [String]] = [:]
            var locationCoordinates: [String: (lat: Double, lon: Double)] = [:]
            
            for index in allIndexes {
                guard let locationName = index.locationName else { continue }
                
                locationPhotoMap[locationName, default: []].append(index.photoIdentifier)
                
                // Store first coordinate as representative
                if locationCoordinates[locationName] == nil {
                    locationCoordinates[locationName] = (lat: index.latitude, lon: index.longitude)
                }
            }
            
            // Convert to LocationAlbum array
            albums = locationPhotoMap
                .filter { !$0.value.isEmpty }
                .map { name, photoIds in
                    let coords = locationCoordinates[name]
                    return LocationAlbum(
                        id: name,
                        name: name,
                        photoCount: photoIds.count,
                        photoIds: photoIds,
                        latitude: coords?.lat,
                        longitude: coords?.lon
                    )
                }
                .sorted { $0.photoCount > $1.photoCount }  // Sort by photo count descending
            
        } catch {
            print("Failed to fetch photo location indexes: \(error)")
            albums = []
        }
        
        isLoading = false
    }
    
    /// Get photo IDs for a specific location
    func getPhotoIds(for locationName: String) -> [String] {
        albums.first { $0.name == locationName }?.photoIds ?? []
    }
    
    /// Get total number of photos across all location albums
    var totalPhotoCount: Int {
        albums.reduce(0) { $0 + $1.photoCount }
    }
    
    /// Get total number of unique locations
    var totalLocationCount: Int {
        albums.count
    }
}
