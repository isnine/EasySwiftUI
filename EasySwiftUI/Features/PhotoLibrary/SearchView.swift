//
//  SearchView.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/28.
//

import Photos
import SwiftData
import SwiftUI

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

// MARK: - Search Result Model

/// Represents the type of search result
enum SearchResultType: Hashable {
    /// One of the 8 recognition categories (landscape, pet, etc.)
    case category
    /// Vision tag/label (e.g., "dog", "cake")
    case thing
    /// Location-based album
    case location
    /// User-created local album
    case local
    
    /// Display name for the result type
    var displayName: String {
        switch self {
        case .category: return "Category"
        case .thing: return "Tag"
        case .location: return "Location"
        case .local: return "Album"
        }
    }
    
    /// SF Symbol icon for the result type
    var icon: String {
        switch self {
        case .category: return "square.grid.2x2"
        case .thing: return "tag"
        case .location: return "location"
        case .local: return "rectangle.stack"
        }
    }
}

/// Represents a single search result item
struct SearchResult: Identifiable, Hashable {
    let id: String
    let type: SearchResultType
    let name: String
    let identifier: String  // Used for navigation (category rawValue, tag name, album ID, etc.)
    let photoCount: Int
    let photoIds: [String]
    
    /// For local albums, store the asset collection
    var assetCollection: PHAssetCollection?
    
    /// For categories, store the category enum
    var category: RecognitionCategory?
    
    /// First photo ID for cover image
    var coverPhotoId: String? {
        photoIds.first
    }
    
    init(
        type: SearchResultType,
        name: String,
        identifier: String,
        photoCount: Int,
        photoIds: [String] = [],
        assetCollection: PHAssetCollection? = nil,
        category: RecognitionCategory? = nil
    ) {
        self.id = "\(type)-\(identifier)"
        self.type = type
        self.name = name
        self.identifier = identifier
        self.photoCount = photoCount
        self.photoIds = photoIds
        self.assetCollection = assetCollection
        self.category = category
    }
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
    
    static func == (lhs: SearchResult, rhs: SearchResult) -> Bool {
        lhs.id == rhs.id
    }
}

// MARK: - Search ViewModel

/// ViewModel for managing album search functionality
@Observable
final class SearchViewModel {
    // MARK: - Public Properties
    
    var searchText = ""
    private(set) var results: [SearchResult] = []
    private(set) var coverImages: [String: PlatformImage] = [:]
    private(set) var isSearching = false
    
    // MARK: - Private Properties
    
    private var searchTask: Task<Void, Never>?
    private let imageManager = PHCachingImageManager()
    
    // MARK: - Public Methods
    
    /// Perform search with debouncing
    func search(modelContext: ModelContext) {
        // Cancel previous search task
        searchTask?.cancel()
        
        let keyword = searchText.trimmingCharacters(in: .whitespaces)
        
        guard !keyword.isEmpty else {
            results = []
            coverImages = [:]
            return
        }
        
        searchTask = Task {
            // 200ms debounce
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled else { return }
            
            await MainActor.run {
                isSearching = true
            }
            
            await performSearch(keyword: keyword, modelContext: modelContext)
            
            await MainActor.run {
                isSearching = false
            }
            
            // Load cover images for results
            await loadCoverImages()
        }
    }
    
    /// Clear search results
    func clearSearch() {
        searchText = ""
        results = []
        coverImages = [:]
        searchTask?.cancel()
    }
    
    // MARK: - Private Methods
    
    @MainActor
    private func performSearch(keyword: String, modelContext: ModelContext) async {
        var allResults: [SearchResult] = []
        
        // 1. Search Category albums (8 major categories)
        let categoryResults = await searchCategories(keyword: keyword, modelContext: modelContext)
        allResults.append(contentsOf: categoryResults)
        
        // 2. Search Things albums (Vision tags)
        let thingsResults = await searchThings(keyword: keyword, modelContext: modelContext)
        allResults.append(contentsOf: thingsResults)
        
        // 3. Search Local albums (user-created albums)
        let localResults = await searchLocalAlbums(keyword: keyword)
        allResults.append(contentsOf: localResults)
        
        // Sort by photo count (descending)
        results = allResults.sorted { $0.photoCount > $1.photoCount }
    }
    
    /// Search through the 8 major categories
    private func searchCategories(keyword: String, modelContext: ModelContext) async -> [SearchResult] {
        // Filter categories by display name matching keyword
        let matchedCategories = RecognitionCategory.allCases.filter {
            $0.displayName.localizedCaseInsensitiveContains(keyword)
        }
        
        guard !matchedCategories.isEmpty else { return [] }
        
        // Fetch all photo tags to count photos per category
        let descriptor = FetchDescriptor<PhotoTag>()
        
        do {
            let allTags = try modelContext.fetch(descriptor)
            
            // Group photos by category
            var categoryPhotoMap: [RecognitionCategory: [String]] = [:]
            
            for photoTag in allTags {
                for categoryId in photoTag.categories {
                    if let category = RecognitionCategory(rawValue: categoryId),
                       matchedCategories.contains(category) {
                        categoryPhotoMap[category, default: []].append(photoTag.photoId)
                    }
                }
            }
            
            // Convert to search results
            return matchedCategories.compactMap { category in
                let photoIds = categoryPhotoMap[category] ?? []
                guard !photoIds.isEmpty else { return nil }
                
                return SearchResult(
                    type: .category,
                    name: category.displayName,
                    identifier: category.rawValue,
                    photoCount: photoIds.count,
                    photoIds: photoIds,
                    category: category
                )
            }
        } catch {
            print("Failed to search categories: \(error)")
            return []
        }
    }
    
    /// Search through Vision tags
    private func searchThings(keyword: String, modelContext: ModelContext) async -> [SearchResult] {
        let descriptor = FetchDescriptor<PhotoTag>()
        
        do {
            let allTags = try modelContext.fetch(descriptor)
            
            // Collect tags matching keyword and their photos
            var tagPhotoMap: [String: [String]] = [:]
            
            for photoTag in allTags {
                for tag in photoTag.tags {
                    // Match tag name with keyword
                    let tagDisplayName = formatTagName(tag.name)
                    if tagDisplayName.localizedCaseInsensitiveContains(keyword) {
                        tagPhotoMap[tag.name, default: []].append(photoTag.photoId)
                    }
                }
            }
            
            // Convert to search results
            return tagPhotoMap.map { tagName, photoIds in
                SearchResult(
                    type: .thing,
                    name: formatTagName(tagName),
                    identifier: tagName,
                    photoCount: photoIds.count,
                    photoIds: photoIds
                )
            }
        } catch {
            print("Failed to search things: \(error)")
            return []
        }
    }
    
    /// Search through local user albums
    private func searchLocalAlbums(keyword: String) async -> [SearchResult] {
        let options = PHFetchOptions()
        let collections = PHAssetCollection.fetchAssetCollections(
            with: .album,
            subtype: .any,
            options: options
        )
        
        var results: [SearchResult] = []
        
        collections.enumerateObjects { collection, _, _ in
            guard let title = collection.localizedTitle,
                  title.localizedCaseInsensitiveContains(keyword) else {
                return
            }
            
            // Count photos in the album
            let assets = PHAsset.fetchAssets(in: collection, options: nil)
            guard assets.count > 0 else { return }
            
            // Get first photo ID for cover
            var photoIds: [String] = []
            if let firstAsset = assets.firstObject {
                photoIds.append(firstAsset.localIdentifier)
            }
            
            results.append(SearchResult(
                type: .local,
                name: title,
                identifier: collection.localIdentifier,
                photoCount: assets.count,
                photoIds: photoIds,
                assetCollection: collection
            ))
        }
        
        return results
    }
    
    /// Load cover images for search results
    private func loadCoverImages() async {
        for result in results {
            guard let photoId = result.coverPhotoId,
                  coverImages[result.id] == nil else { continue }
            
            if let image = await loadThumbnail(for: photoId) {
                await MainActor.run {
                    coverImages[result.id] = image
                }
            }
        }
    }
    
    /// Load a thumbnail image for a photo ID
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
    
    /// Format tag name for display (e.g., "food_cake" -> "Food Cake")
    private func formatTagName(_ tagName: String) -> String {
        tagName
            .replacingOccurrences(of: "_", with: " ")
            .capitalized
    }
}

// MARK: - Search Result Cell

/// A cell view displaying a search result with cover image and info
struct SearchResultCell: View {
    let result: SearchResult
    let coverImage: PlatformImage?
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Cover image with gradient overlay
            ZStack(alignment: .topTrailing) {
                coverImageView
                
                // Type badge
                typeBadge
            }
            .aspectRatio(1, contentMode: .fill)
            .clipped()
            
            // Album info
            VStack(alignment: .leading, spacing: 4) {
                Text(result.name)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .lineLimit(1)
                    .foregroundStyle(.primary)
                
                Text("\(result.photoCount) photos")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
        }
        .background(Color.platformSecondarySystemGroupedBackground)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    // MARK: - Subviews
    
    @ViewBuilder
    private var coverImageView: some View {
        if let image = coverImage {
            Image(platformImage: image)
                .resizable()
                .aspectRatio(contentMode: .fill)
        } else {
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [.gray.opacity(0.2), .gray.opacity(0.4)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay {
                    Image(systemName: result.type.icon)
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                }
        }
    }
    
    private var typeBadge: some View {
        HStack(spacing: 4) {
            Image(systemName: result.type.icon)
                .font(.caption2)
            Text(result.type.displayName)
                .font(.caption2)
                .fontWeight(.medium)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(.ultraThinMaterial)
        .clipShape(Capsule())
        .padding(8)
    }
}

// MARK: - Search View

/// Search view for searching albums in photo library
/// Displayed as a Tab with role: .search
struct SearchView: View {
    @Binding var searchText: String
    @Environment(\.modelContext) private var modelContext
    
    @State private var viewModel = SearchViewModel()
    
    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]
    
    var body: some View {
        NavigationStack {
            contentView
                .navigationTitle("Search")
                .background(Color.platformSystemGroupedBackground)
        }
        .onChange(of: searchText) { _, newValue in
            viewModel.searchText = newValue
            viewModel.search(modelContext: modelContext)
        }
    }
    
    // MARK: - Content Views
    
    @ViewBuilder
    private var contentView: some View {
        if searchText.isEmpty {
            // Empty state - prompt to search
            ContentUnavailableView(
                "Search Albums",
                systemImage: "magnifyingglass",
                description: Text("Enter keywords to search categories, tags, and albums")
            )
        } else if viewModel.isSearching {
            // Loading state
            VStack {
                ProgressView()
                    .scaleEffect(1.2)
                Text("Searching...")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.top, 8)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if viewModel.results.isEmpty {
            // No results
            ContentUnavailableView.search(text: searchText)
        } else {
            // Results grid
            resultsGrid
        }
    }
    
    private var resultsGrid: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(viewModel.results) { result in
                    NavigationLink {
                        destinationView(for: result)
                    } label: {
                        SearchResultCell(
                            result: result,
                            coverImage: viewModel.coverImages[result.id]
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .scrollDismissesKeyboard(.interactively)
    }
    
    // MARK: - Navigation
    
    @ViewBuilder
    private func destinationView(for result: SearchResult) -> some View {
        switch result.type {
        case .category:
            // Navigate to category album
            AlbumPhotoListView(title: result.name, photoIds: result.photoIds)
            
        case .thing:
            // Navigate to tag album
            AlbumPhotoListView(title: result.name, photoIds: result.photoIds)
            
        case .location:
            // Navigate to location album
            AlbumPhotoListView(title: result.name, photoIds: result.photoIds)
            
        case .local:
            // Navigate to local album
            if let collection = result.assetCollection {
                AlbumPhotoListView(title: result.name, assetCollection: collection)
            } else {
                AlbumPhotoListView(title: result.name, photoIds: result.photoIds)
            }
        }
    }
}

#Preview {
    SearchView(searchText: .constant(""))
        .modelContainer(for: PhotoTag.self, inMemory: true)
}

#Preview("With Search Text") {
    SearchView(searchText: .constant("pet"))
        .modelContainer(for: PhotoTag.self, inMemory: true)
}
