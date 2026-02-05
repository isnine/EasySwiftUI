//
//  SmartAlbumView.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/29.
//

import Photos
import SwiftData
import SwiftUI

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Main view displaying smart albums with scanning capability
struct SmartAlbumView: View {
    @Binding var selectedCategory: SmartAlbumCategory
    @Environment(\.modelContext) private var modelContext
    
    @State private var recognitionService = PhotoRecognitionService()
    @State private var thingsViewModel = ThingsAlbumViewModel()
    @State private var categoryViewModel = CategoryAlbumViewModel()
    @State private var typesViewModel = TypesAlbumViewModel()
    @State private var locationViewModel = LocationAlbumViewModel()
    @State private var locationService = LocationService()
    @State private var hasScannedBefore = false
    @State private var hasLocationScanned = false
    @State private var showScanPrompt = true
    @State private var showSettings = false
    
    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]
    
    /// Computed property to determine if scan prompt should be shown
    /// Only show full-screen prompt when albums are empty AND never scanned before
    private var shouldShowScanPrompt: Bool {
        switch selectedCategory {
        case .category:
            return !hasScannedBefore && categoryViewModel.albums.isEmpty && recognitionService.pendingCount > 0
        case .things:
            return !hasScannedBefore && thingsViewModel.albums.isEmpty && recognitionService.pendingCount > 0
        case .types:
            return false
        case .location:
            return false  // Location has its own prompt handling
        }
    }
    
    /// Computed property to determine if location scan prompt should be shown
    /// Only show full-screen prompt when albums are empty AND never scanned before
    private var shouldShowLocationScanPrompt: Bool {
        selectedCategory == .location && 
        !hasLocationScanned && 
        locationViewModel.albums.isEmpty && 
        locationService.pendingCount > 0
    }
    
    /// Computed property to determine if location has pending photos to process
    private var hasLocationPendingPhotos: Bool {
        selectedCategory == .location && hasLocationScanned && locationService.pendingCount > 0
    }
    
    var body: some View {
        NavigationStack {
            contentView
                .navigationTitle("Smart")
                .toolbar {
                    ToolbarItem(placement: .platformTopBarTrailing) {
                        Button {
                            showSettings = true
                        } label: {
                            Image(systemName: "gearshape")
                        }
                    }
                }
                .sheet(isPresented: $showSettings) {
                    NavigationStack {
                        SettingView()
                    }
                }
                .task {
                    await checkScanStatus()
                }
                .onChange(of: selectedCategory) { _, newCategory in
                    Task {
                        await printTabStatus(for: newCategory)
                        if newCategory == .location {
                            // Check location pending count when switching to location tab
                            _ = await locationService.checkPendingPhotos(modelContext: modelContext)
                        }
                        reloadAlbums()
                    }
                }
                .onAppear {
                    setupRefreshCallback()
                }
        }
    }
    
    /// Main content view that switches based on category and scan state
    @ViewBuilder
    private var contentView: some View {
        if shouldShowScanPrompt {
            scanPromptView
        } else if shouldShowLocationScanPrompt {
            locationScanPromptView
        } else {
            albumGridView
        }
    }
    
    // MARK: - Setup
    
    private func setupRefreshCallback() {
        recognitionService.onRefreshNeeded = { [self] in
            reloadAlbums()
        }
        locationService.onRefreshNeeded = { [self] in
            reloadAlbums()
        }
    }
    
    // MARK: - Scan Prompt View
    
    private var scanPromptView: some View {
        VStack(spacing: 24) {
            Spacer()
            
            Image(systemName: "sparkles.rectangle.stack")
                .font(.system(size: 64))
                .foregroundStyle(.primary)
            
            VStack(spacing: 8) {
                Text("Smart Recognition")
                    .font(.title2)
                    .fontWeight(.semibold)
                
                Text("Scan your photo library for auto categorization")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                
                if recognitionService.pendingCount > 0 {
                    Text("\(recognitionService.pendingCount) photos pending scan")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            
            Button {
                Task {
                    await startScanning()
                }
            } label: {
                Text("Start Scan")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 200, height: 50)
                    .background(.primary)
                    .clipShape(Capsule())
            }
            
            Spacer()
        }
        .padding()
    }
    
    // MARK: - Album Grid View
    
    @ViewBuilder
    private var albumGridView: some View {
        // Show centered placeholder for empty states (outside ScrollView for proper centering)
        if shouldShowEmptyPlaceholder {
            emptyPlaceholderView
        } else {
            ScrollView {
                // Scanning progress banner (shown during scanning)
                // Types don't need recognition - they use system smart albums directly
                if selectedCategory == .location {
                    if locationService.isProcessing {
                        locationProcessingBanner
                    } else if locationService.pendingCount > 0 && hasLocationScanned {
                        locationRescanBanner
                    }
                } else if selectedCategory == .category || selectedCategory == .things {
                    if recognitionService.isScanning {
                        scanningProgressBanner
                    }
                    // Rescan banner if there are pending photos (not scanning)
                    else if recognitionService.pendingCount > 0 {
                        rescanBanner
                    }
                }
                // .types: No banner needed - uses PHAssetCollection directly
                
                LazyVGrid(columns: columns, spacing: 12) {
                    switch selectedCategory {
                    case .category:
                        categoryAlbumsContent
                    case .things:
                        thingsAlbumsContent
                    case .types:
                        typesAlbumsContent
                    case .location:
                        locationAlbumsContent
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .scrollTargetLayout()
            }
        }
    }
    
    /// Check if we should show an empty placeholder (albums are empty and not loading)
    private var shouldShowEmptyPlaceholder: Bool {
        switch selectedCategory {
        case .category:
            return categoryViewModel.albums.isEmpty
        case .things:
            return thingsViewModel.albums.isEmpty
        case .types:
            return !typesViewModel.isLoading && typesViewModel.albums.isEmpty
        case .location:
            return !locationViewModel.isLoading && locationViewModel.albums.isEmpty
        }
    }
    
    /// Empty placeholder view for the current category
    @ViewBuilder
    private var emptyPlaceholderView: some View {
        VStack {
            // Show relevant banners above empty state
            switch selectedCategory {
            case .category, .things:
                if recognitionService.isScanning {
                    scanningProgressBanner
                } else if recognitionService.pendingCount > 0 {
                    rescanBanner
                }
            case .types:
                EmptyView()
            case .location:
                if locationService.isProcessing {
                    locationProcessingBanner
                } else if locationService.pendingCount > 0 && hasLocationScanned {
                    locationRescanBanner
                }
            }
            
            // Show the appropriate empty view
            switch selectedCategory {
            case .category:
                EmptyAlbumsView.category(hasScannedBefore: hasScannedBefore)
            case .things:
                EmptyAlbumsView.things(hasScannedBefore: hasScannedBefore)
            case .types:
                EmptyAlbumsView.types
            case .location:
                EmptyAlbumsView.location(hasLocationScanned: hasLocationScanned)
            }
        }
    }
    
    // MARK: - Scanning Progress Banner
    
    private var scanningProgressBanner: some View {
        VStack(spacing: 8) {
            HStack {
                Image(systemName: "sparkles")
                    .foregroundStyle(.primary)
                    .symbolEffect(.pulse, options: .repeating)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("Recognizing photos...")
                        .font(.subheadline)
                        .fontWeight(.medium)
                    
                    Text("\(recognitionService.processedCount) / \(recognitionService.totalCount)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                
                Spacer()
                
                Text("\(Int(recognitionService.progress * 100))%")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundStyle(.primary)
                    .monospacedDigit()
                
                Button("Cancel") {
                    recognitionService.cancelRecognition()
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
            
            ProgressView(value: recognitionService.progress)
                .progressViewStyle(.linear)
                .tint(.primary)
        }
        .padding()
        .background(Color.platformSecondarySystemGroupedBackground)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }
    
    // MARK: - Category Albums Content
    
    @ViewBuilder
    private var categoryAlbumsContent: some View {
        ForEach(categoryViewModel.albums) { album in
            NavigationLink(destination: AlbumPhotoListView(
                title: album.displayName,
                photoIds: album.photoIds
            )) {
                SmartAlbumCardView(
                    title: album.displayName,
                    subtitle: "\(album.photoCount) photos",
                    icon: album.icon,
                    coverPhotoId: album.coverPhotoId
                )
            }
            .buttonStyle(.plain)
        }
    }
    
    // MARK: - Things Albums Content
    
    @ViewBuilder
    private var thingsAlbumsContent: some View {
        ForEach(thingsViewModel.albums) { album in
            NavigationLink(destination: AlbumPhotoListView(
                title: album.tagName,
                photoIds: album.photoIds
            )) {
                SmartAlbumCardView(
                    title: album.tagName,
                    subtitle: "\(album.photoCount) photos",
                    icon: nil,
                    coverPhotoId: album.coverPhotoId
                )
            }
            .buttonStyle(.plain)
        }
    }
    
    // MARK: - Types Albums Content
    
    @ViewBuilder
    private var typesAlbumsContent: some View {
        ForEach(typesViewModel.albums) { album in
            NavigationLink(destination: AlbumPhotoListView(
                title: album.name,
                photoIds: album.photoIds
            )) {
                SmartAlbumCardView(
                    title: album.name,
                    subtitle: "\(album.photoCount) photos",
                    icon: album.icon,
                    coverPhotoId: album.coverPhotoId
                )
            }
            .buttonStyle(.plain)
        }
    }
    
    // MARK: - Location Albums Content
    
    @ViewBuilder
    private var locationAlbumsContent: some View {
        ForEach(locationViewModel.albums) { album in
            NavigationLink(destination: AlbumPhotoListView(
                title: album.name,
                photoIds: album.photoIds
            )) {
                SmartAlbumCardView(
                    title: album.name,
                    subtitle: "\(album.photoCount) photos",
                    icon: album.icon,
                    coverPhotoId: album.coverPhotoId
                )
            }
            .buttonStyle(.plain)
        }
    }
    
    // MARK: - Location Scan Prompt View
    
    private var locationScanPromptView: some View {
        VStack(spacing: 24) {
            Spacer()
            
            Image(systemName: "mappin.and.ellipse")
                .font(.system(size: 64))
                .foregroundStyle(.primary)
            
            VStack(spacing: 8) {
                Text("Location Albums")
                    .font(.title2)
                    .fontWeight(.semibold)
                
                Text("Scan photos to organize by location automatically")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                
                if locationService.pendingCount > 0 {
                    Text("\(locationService.pendingCount) photos with location data")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            
            Button {
                Task {
                    await startLocationScanning()
                }
            } label: {
                Text("Start Location Scan")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 220, height: 50)
                    .background(.primary)
                    .clipShape(Capsule())
            }
            
            Spacer()
        }
        .padding()
    }
    
    // MARK: - Location Processing Banner
    
    private var locationProcessingBanner: some View {
        VStack(spacing: 8) {
            HStack {
                Image(systemName: "mappin.circle.fill")
                    .foregroundStyle(.primary)
                    .symbolEffect(.pulse, options: .repeating)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("Processing locations...")
                        .font(.subheadline)
                        .fontWeight(.medium)
                    
                    Text("\(locationService.processedCount) / \(locationService.totalCount)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                
                Spacer()
                
                Text("\(Int(locationService.progress * 100))%")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundStyle(.primary)
                    .monospacedDigit()
                
                Button("Cancel") {
                    locationService.cancelProcessing()
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
            
            ProgressView(value: locationService.progress)
                .progressViewStyle(.linear)
                .tint(.primary)
        }
        .padding()
        .background(Color.platformSecondarySystemGroupedBackground)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }
    
    // MARK: - Location Rescan Banner
    
    private var locationRescanBanner: some View {
        HStack {
            Image(systemName: "mappin.circle.fill")
                .foregroundStyle(.primary)
                .font(.title3)
            
            VStack(alignment: .leading, spacing: 2) {
                Text("发现新照片")
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                Text("\(locationService.pendingCount) 张照片待识别")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
            
            Button {
                Task {
                    await startLocationScanning()
                }
            } label: {
                Text("继续识别")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(.primary)
                    .clipShape(Capsule())
            }
        }
        .padding()
        .background(Color.platformSecondarySystemGroupedBackground)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }
    
    // MARK: - Rescan Banner
    
    private var rescanBanner: some View {
        HStack {
            Image(systemName: "sparkles")
                .foregroundStyle(.primary)
                .font(.title3)
            
            VStack(alignment: .leading, spacing: 2) {
                Text("发现新照片")
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                Text("\(recognitionService.pendingCount) 张照片待识别")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
            
            Button {
                Task {
                    await startScanning()
                }
            } label: {
                Text("继续识别")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(.primary)
                    .clipShape(Capsule())
            }
        }
        .padding()
        .background(Color.platformSecondarySystemGroupedBackground)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }
    
    // MARK: - Private Methods
    
    private func checkScanStatus() async {
        let pendingCount = await recognitionService.checkPendingPhotos(modelContext: modelContext)
        
        // Check if we have any recognized photos
        let descriptor = FetchDescriptor<PhotoTag>()
        do {
            let count = try modelContext.fetchCount(descriptor)
            hasScannedBefore = count > 0
            showScanPrompt = pendingCount > 0 && !hasScannedBefore
        } catch {
            print("Failed to check scan status: \(error)")
        }
        
        // Check location scan status
        _ = await locationService.checkPendingPhotos(modelContext: modelContext)
        let locationDescriptor = FetchDescriptor<PhotoLocationIndex>()
        do {
            let locationCount = try modelContext.fetchCount(locationDescriptor)
            hasLocationScanned = locationCount > 0
        } catch {
            print("Failed to check location scan status: \(error)")
        }
        
        // Always load albums to check if they're empty (needed for shouldShowScanPrompt logic)
        reloadAlbums()
    }
    
    private func startScanning() async {
        await recognitionService.startRecognition(modelContext: modelContext)
        hasScannedBefore = true
        showScanPrompt = false
        reloadAlbums()
    }
    
    private func startLocationScanning() async {
        await locationService.startProcessing(modelContext: modelContext)
        hasLocationScanned = true
        reloadAlbums()
    }
    
    private func reloadAlbums() {
        switch selectedCategory {
        case .category:
            categoryViewModel.loadAlbums(modelContext: modelContext)
        case .things:
            thingsViewModel.loadAlbums(modelContext: modelContext)
        case .types:
            typesViewModel.loadAlbums()
        case .location:
            locationViewModel.loadAlbums(modelContext: modelContext)
        }
    }
    
    /// Print status when switching tabs
    @MainActor
    private func printTabStatus(for category: SmartAlbumCategory) async {
        print("\n[SmartAlbum] ========== 切换到 \(category.rawValue) ==========")
        
        switch category {
        case .category:
            let descriptor = FetchDescriptor<PhotoTag>()
            let cachedCount = (try? modelContext.fetchCount(descriptor)) ?? 0
            let pendingCount = recognitionService.pendingCount
            let albumCount = categoryViewModel.albums.count
            let totalPhotos = categoryViewModel.albums.reduce(0) { $0 + $1.photoCount }
            
            print("[SmartAlbum] Category Tab 状态:")
            print("  - 已缓存照片: \(cachedCount) 张")
            print("  - 待识别照片: \(pendingCount) 张")
            print("  - 相册数量: \(albumCount) 个")
            print("  - 相册总照片: \(totalPhotos) 张")
            
        case .things:
            let descriptor = FetchDescriptor<PhotoTag>()
            let cachedCount = (try? modelContext.fetchCount(descriptor)) ?? 0
            let pendingCount = recognitionService.pendingCount
            let albumCount = thingsViewModel.albums.count
            let totalPhotos = thingsViewModel.albums.reduce(0) { $0 + $1.photoCount }
            
            print("[SmartAlbum] Things Tab 状态:")
            print("  - 已缓存照片: \(cachedCount) 张")
            print("  - 待识别照片: \(pendingCount) 张")
            print("  - 相册数量: \(albumCount) 个")
            print("  - 相册总照片: \(totalPhotos) 张")
            
        case .types:
            let albumCount = typesViewModel.albums.count
            let totalPhotos = typesViewModel.albums.reduce(0) { $0 + $1.photoCount }
            
            print("[SmartAlbum] Types Tab 状态:")
            print("  - 系统相册数量: \(albumCount) 个")
            print("  - 相册总照片: \(totalPhotos) 张")
            
        case .location:
            let descriptor = FetchDescriptor<PhotoLocationIndex>()
            let cachedCount = (try? modelContext.fetchCount(descriptor)) ?? 0
            _ = await locationService.checkPendingPhotos(modelContext: modelContext)
            let pendingCount = locationService.pendingCount
            let albumCount = locationViewModel.albums.count
            let totalPhotos = locationViewModel.totalLocationCount
            
            print("[SmartAlbum] Location Tab 状态:")
            print("  - 已缓存照片: \(cachedCount) 张")
            print("  - 待识别照片: \(pendingCount) 张")
            print("  - 城市数量: \(albumCount) 个")
            print("  - 相册总照片: \(totalPhotos) 张")
        }
        
        print("[SmartAlbum] ==========================================\n")
    }
}

// MARK: - Smart Album Card View

/// A card view for displaying smart albums with on-demand cover image loading
private struct SmartAlbumCardView: View {
    let title: String
    let subtitle: String
    let icon: String?
    let coverPhotoId: String?
    
    @State private var coverImage: PlatformImage?
    
    private static let imageManager = PHCachingImageManager()
    
    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .bottomLeading) {
                // Cover image
                coverImageView
                    .frame(width: geometry.size.width, height: geometry.size.height)
                
                // Bottom gradient overlay
                LinearGradient(
                    colors: [.clear, .black.opacity(0.6)],
                    startPoint: .center,
                    endPoint: .bottom
                )
                
                // Title and count labels
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        if let icon = icon {
                            Image(systemName: icon)
                                .font(.caption)
                        }
                        Text(title)
                            .font(.headline)
                    }
                    .foregroundStyle(.white)
                    
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.8))
                }
                .padding(12)
            }
            .clipped()
        }
        .aspectRatio(1, contentMode: .fill)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .task {
            await loadCoverImage()
        }
    }
    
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
                        colors: [.gray.opacity(0.3), .gray.opacity(0.5)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay {
                    Image(systemName: "photo.on.rectangle")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                }
        }
    }
    
    // MARK: - Private Methods
    
    private func loadCoverImage() async {
        guard let photoId = coverPhotoId, coverImage == nil else { return }
        
        let fetchResult = PHAsset.fetchAssets(
            withLocalIdentifiers: [photoId],
            options: nil
        )
        
        guard let asset = fetchResult.firstObject else { return }
        
        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true
        options.isSynchronous = false
        
        let targetSize = CGSize(width: 400, height: 400)
        
        let image: PlatformImage? = await withCheckedContinuation { continuation in
            var hasResumed = false
            Self.imageManager.requestImage(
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
        
        await MainActor.run {
            self.coverImage = image
        }
    }
}

#Preview {
    @Previewable @State var category: SmartAlbumCategory = .category
    SmartAlbumView(selectedCategory: $category)
        .modelContainer(for: PhotoTag.self, inMemory: true)
}
