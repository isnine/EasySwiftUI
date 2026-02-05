//
//  PhotoDetailViewModel.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/29.
//

import Photos
import SwiftUI

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// ViewModel for managing photo detail state and actions
@Observable
final class PhotoDetailViewModel {
    private(set) var currentIndex: Int
    private(set) var photos: [PhotoDetail]
    private(set) var currentDisplayedImage: PlatformImage?
    private(set) var isLoading = false
    private(set) var showControls = true
    
    private let imageManager = PHCachingImageManager()
    
    var currentPhoto: PhotoDetail? {
        guard currentIndex >= 0 && currentIndex < photos.count else { return nil }
        return photos[currentIndex]
    }
    
    var formattedDate: String {
        guard let date = currentPhoto?.creationDate else { return "" }
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d, yyyy"
        return formatter.string(from: date)
    }
    
    var formattedTime: String {
        guard let date = currentPhoto?.creationDate else { return "" }
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }
    
    init(photos: [PhotoDetail], initialIndex: Int) {
        self.photos = photos
        self.currentIndex = initialIndex
    }
    
    convenience init(photoItems: [PhotoItem], initialIndex: Int) {
        let details = photoItems.map { PhotoDetail(from: $0) }
        self.init(photos: details, initialIndex: initialIndex)
    }
    
    // MARK: - Navigation
    
    func goToPhoto(at index: Int) {
        guard index >= 0 && index < photos.count else { return }
        currentIndex = index
        currentDisplayedImage = nil
    }
    
    func goToNextPhoto() {
        if currentIndex < photos.count - 1 {
            goToPhoto(at: currentIndex + 1)
        }
    }
    
    func goToPreviousPhoto() {
        if currentIndex > 0 {
            goToPhoto(at: currentIndex - 1)
        }
    }
    
    // MARK: - Image Loading
    
    func loadFullSizeImage() async {
        guard let photo = currentPhoto else { return }
        
        isLoading = true
        
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.isNetworkAccessAllowed = true
        options.isSynchronous = false
        
        let targetSize = CGSize(
            width: CGFloat(photo.pixelWidth),
            height: CGFloat(photo.pixelHeight)
        )
        
        let image = await withCheckedContinuation { continuation in
            imageManager.requestImage(
                for: photo.asset,
                targetSize: targetSize,
                contentMode: .aspectFit,
                options: options
            ) { image, info in
                let isDegraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
                if !isDegraded {
                    continuation.resume(returning: image)
                }
            }
        }
        
        currentDisplayedImage = image
        isLoading = false
    }
    
    func loadThumbnail(for photo: PhotoDetail, size: CGSize) async -> PlatformImage? {
        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true
        options.isSynchronous = false
        
        return await withCheckedContinuation { continuation in
            var hasResumed = false
            imageManager.requestImage(
                for: photo.asset,
                targetSize: size,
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
    
    // MARK: - Actions
    
    func toggleFavorite() async {
        guard let photo = currentPhoto else { return }
        
        do {
            try await PHPhotoLibrary.shared().performChanges {
                let request = PHAssetChangeRequest(for: photo.asset)
                request.isFavorite = !photo.isFavorite
            }
            // Refresh the photo list to reflect changes
            await refreshCurrentPhoto()
        } catch {
            print("Failed to toggle favorite: \(error)")
        }
    }
    
    /// Deletes the current photo using system confirmation dialog.
    /// - Returns: `true` if view should dismiss (no photos left), `false` otherwise
    func deletePhoto() async -> Bool {
        guard let photo = currentPhoto else { return false }
        
        do {
            // System will show confirmation dialog automatically
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.deleteAssets([photo.asset] as NSArray)
            }
            
            // User confirmed deletion - remove from local array
            let deletedIndex = currentIndex
            photos.remove(at: deletedIndex)
            
            // If no photos left, signal view to dismiss
            if photos.isEmpty {
                return true
            }
            
            // Move to next photo, or stay at last if we deleted the last one
            if deletedIndex >= photos.count {
                currentIndex = photos.count - 1
            }
            // Otherwise currentIndex now points to the next photo automatically
            
            return false
        } catch {
            // User cancelled or deletion failed - stay on current photo
            print("Failed to delete photo: \(error)")
            return false
        }
    }
    
    func toggleControls() {
        withAnimation(.easeInOut(duration: 0.2)) {
            showControls.toggle()
        }
    }
    
    /// Updates the currently displayed image (called by PhotoPageView when image loads)
    func setCurrentDisplayedImage(_ image: PlatformImage?) {
        currentDisplayedImage = image
    }
    
    /// Returns the current photo's image for sharing.
    /// Returns cached image if available, otherwise loads it.
    func getImageForSharing() async -> PlatformImage? {
        // Return cached image if available
        if let cached = currentDisplayedImage {
            return cached
        }
        
        // Fall back to loading if no cached image
        guard let photo = currentPhoto else { return nil }
        
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.isNetworkAccessAllowed = true
        options.isSynchronous = false
        
        let targetSize = CGSize(
            width: CGFloat(photo.pixelWidth),
            height: CGFloat(photo.pixelHeight)
        )
        
        return await withCheckedContinuation { continuation in
            var hasResumed = false
            imageManager.requestImage(
                for: photo.asset,
                targetSize: targetSize,
                contentMode: .aspectFit,
                options: options
            ) { image, info in
                let isDegraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
                guard !hasResumed, !isDegraded else { return }
                hasResumed = true
                continuation.resume(returning: image)
            }
        }
    }
    
    // MARK: - Private
    
    private func refreshCurrentPhoto() async {
        guard currentIndex < photos.count else { return }
        
        let options = PHFetchOptions()
        let result = PHAsset.fetchAssets(
            withLocalIdentifiers: [photos[currentIndex].id],
            options: options
        )
        
        if let asset = result.firstObject {
            photos[currentIndex] = PhotoDetail(asset: asset)
        }
    }
}
