//
//  SmartAlbum.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/29.
//

import Foundation

/// Represents a smart album with cover image and metadata
struct SmartAlbum: Identifiable, Hashable {
    let id: UUID
    let title: String
    let photoCount: Int
    let coverImageName: String
    
    init(id: UUID = UUID(), title: String, photoCount: Int, coverImageName: String) {
        self.id = id
        self.title = title
        self.photoCount = photoCount
        self.coverImageName = coverImageName
    }
}

// MARK: - Mock Data

extension SmartAlbum {
    /// Mock albums for preview and development
    static let mockAlbums: [SmartAlbum] = [
        SmartAlbum(title: "风景", photoCount: 4119, coverImageName: "photo1"),
        SmartAlbum(title: "人物", photoCount: 2847, coverImageName: "photo2"),
        SmartAlbum(title: "美食", photoCount: 1563, coverImageName: "photo3"),
        SmartAlbum(title: "旅行", photoCount: 892, coverImageName: "photo4"),
        SmartAlbum(title: "宠物", photoCount: 456, coverImageName: "photo5"),
        SmartAlbum(title: "建筑", photoCount: 328, coverImageName: "photo6"),
        SmartAlbum(title: "夜景", photoCount: 215, coverImageName: "photo7"),
        SmartAlbum(title: "花卉", photoCount: 189, coverImageName: "photo8")
    ]
}
