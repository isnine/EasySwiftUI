//
//  LocationService.swift
//  EasySwiftUI
//
//  Created by Zander on 2026/02/01.
//

import CoreLocation
import Foundation
import Photos
import SwiftData

/// Service for processing photo locations and reverse geocoding
///
/// ## 优化策略：坐标区域缓存
/// 当一张照片完成地理编码后，会将结果缓存到约 11 公里范围（0.1 度）内。
/// 后续落入相同区域的照片将直接复用该结果，无需再调用 CLGeocoder，显著提升速度。
@Observable
final class LocationService {
    // MARK: - Published Properties
    
    private(set) var isProcessing = false
    private(set) var processedCount = 0
    private(set) var totalCount = 0
    private(set) var pendingCount = 0
    
    /// 跳过（使用缓存）的照片数量
    private(set) var skippedCount = 0
    
    /// 实际调用 CLGeocoder 的次数
    private(set) var geocodeCallCount = 0
    
    /// Progress value from 0.0 to 1.0
    var progress: Double {
        guard totalCount > 0 else { return 0 }
        return Double(processedCount) / Double(totalCount)
    }
    
    /// Callback when albums need to be refreshed
    var onRefreshNeeded: (() -> Void)?
    
    // MARK: - Private Properties
    
    private let geocoder = CLGeocoder()
    private var isCancelled = false
    
    /// Interval between geocode requests (Apple recommends ~1 request per second)
    private var intervalTime: TimeInterval = 0.5
    
    /// Batch size for periodic UI refresh
    private let refreshBatchSize = 20
    
    // MARK: - Public Methods
    
    /// Check how many photos have location data pending processing
    @MainActor
    func checkPendingPhotos(modelContext: ModelContext) async -> Int {
        // Get all photos with location from Photos library
        let photosWithLocation = await countPhotosWithLocation()
        
        // Get already processed photos from SwiftData
        let descriptor = FetchDescriptor<PhotoLocationIndex>()
        let processedCount = (try? modelContext.fetchCount(descriptor)) ?? 0
        
        pendingCount = max(0, photosWithLocation - processedCount)
        return pendingCount
    }
    
    /// Start processing locations for all photos with GPS data
    @MainActor
    func startProcessing(modelContext: ModelContext) async {
        guard !isProcessing else { return }
        
        isProcessing = true
        isCancelled = false
        processedCount = 0
        skippedCount = 0
        geocodeCallCount = 0
        intervalTime = 0.5
        
        // Step 1: Collect all photos with location data
        let photosToProcess = await collectPhotosWithLocation(modelContext: modelContext)
        totalCount = photosToProcess.count
        
        guard totalCount > 0 else {
            isProcessing = false
            return
        }
        
        // Step 2: Process each photo (with region caching optimization)
        for (index, photoInfo) in photosToProcess.enumerated() {
            guard !isCancelled else { break }
            
            await geocodePhotoWithCache(photoInfo, modelContext: modelContext)
            processedCount = index + 1
            
            // Periodic refresh for UI updates
            if processedCount % refreshBatchSize == 0 {
                onRefreshNeeded?()
            }
        }
        
        // Final refresh
        print("[LocationService] 处理完成: 总计 \(totalCount), 缓存命中 \(skippedCount), API调用 \(geocodeCallCount)")
        onRefreshNeeded?()
        isProcessing = false
    }
    
    /// Cancel the current processing
    func cancelProcessing() {
        isCancelled = true
    }
    
    // MARK: - Private Methods
    
    /// Count photos in library that have location data
    private func countPhotosWithLocation() async -> Int {
        await withCheckedContinuation { continuation in
            var count = 0
            
            let options = PHFetchOptions()
            options.predicate = NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)
            
            let fetchResult = PHAsset.fetchAssets(with: options)
            fetchResult.enumerateObjects { asset, _, _ in
                if asset.location != nil {
                    count += 1
                }
            }
            
            continuation.resume(returning: count)
        }
    }
    
    /// Collect all photos with location that haven't been processed yet
    private func collectPhotosWithLocation(modelContext: ModelContext) async -> [(id: String, location: CLLocation)] {
        // Get already processed photo IDs
        let descriptor = FetchDescriptor<PhotoLocationIndex>()
        let existingIndexes = (try? modelContext.fetch(descriptor)) ?? []
        let processedIds = Set(existingIndexes.map { $0.photoIdentifier })
        
        return await withCheckedContinuation { continuation in
            var photos: [(id: String, location: CLLocation)] = []
            
            let options = PHFetchOptions()
            options.predicate = NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)
            options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
            
            let fetchResult = PHAsset.fetchAssets(with: options)
            fetchResult.enumerateObjects { asset, _, _ in
                if let location = asset.location,
                   !processedIds.contains(asset.localIdentifier) {
                    photos.append((id: asset.localIdentifier, location: location))
                }
            }
            
            continuation.resume(returning: photos)
        }
    }
    
    /// 基于区域缓存的地理编码处理
    /// 首先检查同一区域（0.1度范围）内是否已有解析结果，如有则直接复用
    @MainActor
    private func geocodePhotoWithCache(_ photoInfo: (id: String, location: CLLocation), modelContext: ModelContext) async {
        let photoId = photoInfo.id
        let location = photoInfo.location
        let lat = location.coordinate.latitude
        let lon = location.coordinate.longitude
        
        // 计算四舍五入后的坐标（约11公里精度）
        let roundedLat = lat.roundedTo(places: 1)
        let roundedLon = lon.roundedTo(places: 1)
        
        // Step 1: 查询同区域内是否已有解析结果
        if let cachedCityName = await findCachedLocation(
            roundedLat: roundedLat,
            roundedLon: roundedLon,
            modelContext: modelContext
        ) {
            // 缓存命中！直接使用已有结果
            let index = PhotoLocationIndex(
                photoIdentifier: photoId,
                latitude: lat,
                longitude: lon
            )
            index.locationName = cachedCityName.isEmpty ? nil : cachedCityName
            index.geocodeStatus = cachedCityName.isEmpty ? .noLocation : .completed
            index.processedAt = Date()
            modelContext.insert(index)
            
            // 更新 LocationData 计数
            if !cachedCityName.isEmpty {
                await updateLocationData(
                    name: cachedCityName,
                    latitude: lat,
                    longitude: lon,
                    modelContext: modelContext
                )
            }
            
            try? modelContext.save()
            skippedCount += 1
            return
        }
        
        // Step 2: 缓存未命中，需要调用 CLGeocoder
        geocodeCallCount += 1
        
        let index = PhotoLocationIndex(
            photoIdentifier: photoId,
            latitude: lat,
            longitude: lon
        )
        index.geocodeStatus = .processing
        modelContext.insert(index)
        
        // Perform reverse geocoding
        do {
            let placemarks = try await geocoder.reverseGeocodeLocation(location)
            
            if let placemark = placemarks.first {
                // Extract city-level location name
                let cityName = placemark.locality
                    ?? placemark.subAdministrativeArea
                    ?? placemark.administrativeArea
                    ?? placemark.country
                    ?? "Unknown"
                
                index.locationName = cityName
                index.geocodeStatus = .completed
                index.processedAt = Date()
                
                // Update or create LocationData for this city
                await updateLocationData(
                    name: cityName,
                    latitude: lat,
                    longitude: lon,
                    modelContext: modelContext
                )
                
                // Reset interval on success
                intervalTime = 0.5
            } else {
                index.geocodeStatus = .noLocation
                index.processedAt = Date()
            }
        } catch {
            handleGeocodeError(error, for: index)
        }
        
        try? modelContext.save()
        
        // Wait before next request to respect API limits
        try? await Task.sleep(nanoseconds: UInt64(intervalTime * 1_000_000_000))
    }
    
    /// 查询同区域内是否已有解析结果
    /// - Parameters:
    ///   - roundedLat: 四舍五入后的纬度
    ///   - roundedLon: 四舍五入后的经度
    /// - Returns: 城市名称（如果找到），空字符串表示该区域无法解析，nil 表示未缓存
    private func findCachedLocation(
        roundedLat: Double,
        roundedLon: Double,
        modelContext: ModelContext
    ) async -> String? {
        let completedStatus = GeocodeStatus.completed.rawValue
        let noLocationStatus = GeocodeStatus.noLocation.rawValue
        
        // 查询同区域内已完成的记录
        var descriptor = FetchDescriptor<PhotoLocationIndex>(
            predicate: #Predicate {
                $0.roundedLatitude == roundedLat &&
                $0.roundedLongitude == roundedLon &&
                ($0.geocodeStatusRaw == completedStatus || $0.geocodeStatusRaw == noLocationStatus)
            }
        )
        descriptor.fetchLimit = 1
        
        guard let cachedIndex = try? modelContext.fetch(descriptor).first else {
            return nil  // 该区域无缓存
        }
        
        // 返回缓存的城市名称（可能为空字符串表示无法解析）
        return cachedIndex.locationName ?? ""
    }
    
    /// Update or create LocationData for a city
    private func updateLocationData(
        name: String,
        latitude: Double,
        longitude: Double,
        modelContext: ModelContext
    ) async {
        // Check if location already exists
        var descriptor = FetchDescriptor<LocationData>(
            predicate: #Predicate { $0.name == name }
        )
        descriptor.fetchLimit = 1
        
        if let existingLocation = try? modelContext.fetch(descriptor).first {
            existingLocation.photoCount += 1
        } else {
            let newLocation = LocationData(
                name: name,
                latitude: latitude,
                longitude: longitude
            )
            newLocation.photoCount = 1
            modelContext.insert(newLocation)
        }
    }
    
    /// Handle geocoding errors with exponential backoff
    private func handleGeocodeError(_ error: Error, for index: PhotoLocationIndex) {
        let nsError = error as NSError
        
        // Check for rate limiting (error code 2 or network errors)
        if nsError.domain == kCLErrorDomain {
            switch CLError.Code(rawValue: nsError.code) {
            case .network, .geocodeCanceled:
                // Retry later - use exponential backoff
                intervalTime = min(intervalTime * 2, 64)
                index.geocodeStatus = .pending
            case .geocodeFoundNoResult:
                index.geocodeStatus = .noLocation
                index.processedAt = Date()
            default:
                index.geocodeStatus = .failed
                index.processedAt = Date()
            }
        } else {
            index.geocodeStatus = .failed
            index.processedAt = Date()
        }
    }
}
