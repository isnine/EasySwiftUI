//
//  PhotoTag.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/29.
//

import Foundation
import SwiftData

/// Represents a single tag with confidence from Vision framework
struct TagEntry: Codable, Hashable {
    let name: String       // Vision label (e.g., "food_cake", "dog")
    let confidence: Float  // Confidence score 0.0 ~ 1.0
}

/// SwiftData model for storing photo recognition results
@Model
final class PhotoTag {
    /// Unique identifier for the photo (PHAsset.localIdentifier)
    @Attribute(.unique) var photoId: String
    
    /// Top 5 tags from Vision recognition
    var tags: [TagEntry]
    
    /// Mapped category IDs (e.g., ["food", "landscape"])
    var categories: [String]
    
    /// When the photo was recognized
    var recognizedAt: Date
    
    init(
        photoId: String,
        tags: [TagEntry] = [],
        categories: [String] = [],
        recognizedAt: Date = Date()
    ) {
        self.photoId = photoId
        self.tags = tags
        self.categories = categories
        self.recognizedAt = recognizedAt
    }
}

// MARK: - Convenience Extensions

extension PhotoTag {
    /// Primary category (first in the list, or "other" if empty)
    var primaryCategory: String {
        categories.first ?? "other"
    }
    
    /// Primary tag name (highest confidence)
    var primaryTag: String? {
        tags.first?.name
    }
    
    /// Check if photo belongs to a specific category
    func belongsTo(category: String) -> Bool {
        categories.contains(category)
    }
}
