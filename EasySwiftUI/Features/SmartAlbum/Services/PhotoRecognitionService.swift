//
//  PhotoRecognitionService.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/29.
//

import Foundation
import Photos
import SwiftData
import SwiftUI
import Vision

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Service for recognizing photos using Apple Vision framework
@Observable
final class PhotoRecognitionService {
    // MARK: - Public State
    
    private(set) var isScanning = false
    private(set) var progress: Double = 0  // 0.0 ~ 1.0
    private(set) var processedCount = 0
    private(set) var totalCount = 0
    private(set) var pendingCount = 0  // Photos waiting to be scanned
    
    // MARK: - Private Properties
    
    private let imageManager = PHCachingImageManager()
    private var scanTask: Task<Void, Never>?
    private let maxConcurrent = 5
    private let batchSize = 50
    private let refreshInterval = 100  // Refresh albums every N photos
    
    /// Callback invoked every `refreshInterval` photos to refresh UI
    var onRefreshNeeded: (() -> Void)?
    
    // MARK: - Public Methods
    
    /// Check how many photos need to be scanned
    func checkPendingPhotos(modelContext: ModelContext) async -> Int {
        let allPhotoIds = await fetchAllPhotoIds()
        let recognizedIds = fetchRecognizedPhotoIds(modelContext: modelContext)
        let pendingIds = allPhotoIds.subtracting(recognizedIds)
        
        await MainActor.run {
            self.pendingCount = pendingIds.count
        }
        
        return pendingIds.count
    }
    
    /// Start recognition for all unprocessed photos
    func startRecognition(modelContext: ModelContext) async {
        guard !isScanning else { return }
        
        await MainActor.run {
            self.isScanning = true
            self.progress = 0
            self.processedCount = 0
        }
        
        // Get photos that need processing
        let allPhotoIds = await fetchAllPhotoIds()
        let recognizedIds = fetchRecognizedPhotoIds(modelContext: modelContext)
        let pendingIds = allPhotoIds.subtracting(recognizedIds)
        
        await MainActor.run {
            self.totalCount = pendingIds.count
            self.pendingCount = pendingIds.count
        }
        
        guard !pendingIds.isEmpty else {
            await MainActor.run {
                self.isScanning = false
            }
            return
        }
        
        // Fetch assets for pending photos
        let assets = fetchAssets(for: Array(pendingIds))
        
        // Process with concurrency control
        await processPhotos(assets, modelContext: modelContext)
        
        await MainActor.run {
            self.isScanning = false
            self.pendingCount = 0
        }
    }
    
    /// Cancel ongoing recognition
    func cancelRecognition() {
        scanTask?.cancel()
        scanTask = nil
        isScanning = false
    }
    
    // MARK: - Photo Fetching
    
    private func fetchAllPhotoIds() async -> Set<String> {
        await withCheckedContinuation { continuation in
            var ids = Set<String>()
            
            let options = PHFetchOptions()
            options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
            
            let fetchResult = PHAsset.fetchAssets(with: .image, options: options)
            fetchResult.enumerateObjects { asset, _, _ in
                ids.insert(asset.localIdentifier)
            }
            
            continuation.resume(returning: ids)
        }
    }
    
    private func fetchRecognizedPhotoIds(modelContext: ModelContext) -> Set<String> {
        let descriptor = FetchDescriptor<PhotoTag>()
        
        do {
            let results = try modelContext.fetch(descriptor)
            return Set(results.map { $0.photoId })
        } catch {
            print("Failed to fetch recognized photo IDs: \(error)")
            return []
        }
    }
    
    private func fetchAssets(for photoIds: [String]) -> [PHAsset] {
        let options = PHFetchOptions()
        let fetchResult = PHAsset.fetchAssets(withLocalIdentifiers: photoIds, options: options)
        
        var assets: [PHAsset] = []
        fetchResult.enumerateObjects { asset, _, _ in
            assets.append(asset)
        }
        
        return assets
    }
    
    // MARK: - Recognition Processing
    
    private func processPhotos(_ photos: [PHAsset], modelContext: ModelContext) async {
        var pendingRecords: [PhotoTag] = []
        var lastRefreshCount = 0
        
        await withTaskGroup(of: (String, [TagEntry]?).self) { group in
            var iterator = photos.makeIterator()
            var activeCount = 0
            
            // Start initial batch
            while activeCount < maxConcurrent, let photo = iterator.next() {
                group.addTask {
                    let tags = await self.recognizePhoto(photo)
                    return (photo.localIdentifier, tags)
                }
                activeCount += 1
            }
            
            // Process results and add new tasks
            for await (photoId, tags) in group {
                // Always save a PhotoTag record, even if recognition failed (empty tags)
                // This prevents re-processing the same photos on next launch
                let validTags = tags ?? []
                let categories = CategoryKeywords.assignCategories(tags: validTags)
                let photoTag = PhotoTag(
                    photoId: photoId,
                    tags: validTags,
                    categories: categories.map { $0.rawValue }
                )
                pendingRecords.append(photoTag)
                
                await MainActor.run {
                    self.processedCount += 1
                    self.progress = Double(self.processedCount) / Double(self.totalCount)
                }
                
                // Batch save
                if pendingRecords.count >= batchSize {
                    saveBatch(pendingRecords, modelContext: modelContext)
                    pendingRecords.removeAll()
                }
                
                // Trigger refresh every refreshInterval photos
                if processedCount - lastRefreshCount >= refreshInterval {
                    lastRefreshCount = processedCount
                    await MainActor.run {
                        self.onRefreshNeeded?()
                    }
                }
                
                // Add next task
                if let photo = iterator.next() {
                    group.addTask {
                        let tags = await self.recognizePhoto(photo)
                        return (photo.localIdentifier, tags)
                    }
                }
            }
        }
        
        // Save remaining records
        if !pendingRecords.isEmpty {
            saveBatch(pendingRecords, modelContext: modelContext)
        }
        
        // Final refresh after completion
        await MainActor.run {
            self.onRefreshNeeded?()
        }
    }
    
    private func saveBatch(_ records: [PhotoTag], modelContext: ModelContext) {
        print("[PhotoRecognitionService] 📝 Insert batch: \(records.count) PhotoTag records")
        for record in records {
            modelContext.insert(record)
        }
        
        do {
            try modelContext.save()
            print("[PhotoRecognitionService] ✅ Save batch success: \(records.count) records")
        } catch {
            print("[PhotoRecognitionService] ❌ Failed to save batch: \(error)")
        }
    }
    
    // MARK: - Vision Recognition
    
    /// Recognize a single photo using two-stage approach
    private func recognizePhoto(_ asset: PHAsset) async -> [TagEntry]? {
        guard let ciImage = await loadThumbnail(for: asset) else {
            return nil
        }
        
        // Stage 1: Try pet detection first
        if let petResult = await detectPet(ciImage) {
            return [petResult]
        }
        
        // Stage 2: General classification
        return await classifyImage(ciImage)
    }
    
    /// Load a 256x256 thumbnail for Vision processing
    private func loadThumbnail(for asset: PHAsset) async -> CIImage? {
        await withCheckedContinuation { continuation in
            let options = PHImageRequestOptions()
            options.isSynchronous = false
            options.resizeMode = .fast
            options.deliveryMode = .fastFormat
            options.isNetworkAccessAllowed = true
            
            imageManager.requestImage(
                for: asset,
                targetSize: CGSize(width: 256, height: 256),
                contentMode: .aspectFill,
                options: options
            ) { image, _ in
                guard let uiImage = image,
                      let ciImage = CIImage(platformImage: uiImage)
                else {
                    continuation.resume(returning: nil)
                    return
                }
                continuation.resume(returning: ciImage)
            }
        }
    }
    
    /// Stage 1: Pet detection using VNRecognizeAnimalsRequest
    private func detectPet(_ ciImage: CIImage) async -> TagEntry? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let request = VNRecognizeAnimalsRequest()
                let handler = VNImageRequestHandler(ciImage: ciImage, orientation: .up)
                
                do {
                    try handler.perform([request])
                } catch {
                    continuation.resume(returning: nil)
                    return
                }
                
                guard let results = request.results,
                      let firstAnimal = results.first,
                      let label = firstAnimal.labels.first,
                      label.confidence >= 0.5  // 50% threshold
                else {
                    continuation.resume(returning: nil)
                    return
                }
                
                // Apple returns "Cat" or "Dog" - convert to lowercase
                let tagName = label.identifier.lowercased()
                continuation.resume(returning: TagEntry(name: tagName, confidence: label.confidence))
            }
        }
    }
    
    /// Stage 2: General classification using VNClassifyImageRequest
    private func classifyImage(_ ciImage: CIImage) async -> [TagEntry]? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let request = VNClassifyImageRequest()
                let handler = VNImageRequestHandler(ciImage: ciImage, orientation: .up)
                
                do {
                    try handler.perform([request])
                } catch {
                    continuation.resume(returning: nil)
                    return
                }
                
                guard let results = request.results else {
                    continuation.resume(returning: nil)
                    return
                }
                
                // Filter >= 5% confidence, take Top 5
                let filtered = results
                    .filter { $0.confidence >= 0.05 }
                    .prefix(5)
                    .map { TagEntry(name: $0.identifier, confidence: $0.confidence) }
                
                continuation.resume(returning: filtered.isEmpty ? nil : Array(filtered))
            }
        }
    }
}
