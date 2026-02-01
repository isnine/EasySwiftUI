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
        intervalTime = 0.5  // Match Easy project's initial interval
        
        // Step 1: Collect all photos with location data
        print("[LocationService] 开始处理位置信息...")
        let photosToProcess = await collectPhotosWithLocation(modelContext: modelContext)
        totalCount = photosToProcess.count
        print("[LocationService] 找到 \(totalCount) 张待处理照片")
        
        guard totalCount > 0 else {
            print("[LocationService] 没有需要处理的照片")
            isProcessing = false
            return
        }
        
        // Step 2: Pre-build cache lookup map for O(1) access
        print("[LocationService] 构建缓存索引...")
        let cacheMap = await buildCacheMap(modelContext: modelContext)
        print("[LocationService] 缓存索引包含 \(cacheMap.count) 个区域")
        
        // Step 3: Separate photos into cached (fast) and uncached (needs API)
        var cachedPhotos: [(id: String, location: CLLocation)] = []
        var uncachedPhotos: [(id: String, location: CLLocation)] = []
        
        for photoInfo in photosToProcess {
            let roundedLat = photoInfo.location.coordinate.latitude.roundedTo(places: 0)
            let roundedLon = photoInfo.location.coordinate.longitude.roundedTo(places: 0)
            let cacheKey = "\(roundedLat),\(roundedLon)"
            
            if cacheMap[cacheKey] != nil {
                cachedPhotos.append(photoInfo)
            } else {
                uncachedPhotos.append(photoInfo)
            }
        }
        print("[LocationService] 分类完成: 缓存命中 \(cachedPhotos.count) 张, 需要API \(uncachedPhotos.count) 张")
        
        // Step 4: Process cached photos in rapid batches (no API delay needed)
        if !cachedPhotos.isEmpty {
            print("[LocationService] 开始处理缓存照片...")
        }
        let cacheBatchSize = 100
        var cachedBatchCount = 0
        for batch in cachedPhotos.chunked(into: cacheBatchSize) {
            guard !isCancelled else { break }
            
            for photoInfo in batch {
                guard !isCancelled else { break }
                await processCachedPhoto(photoInfo, cacheMap: cacheMap, modelContext: modelContext)
                processedCount += 1
            }
            cachedBatchCount += batch.count
            print("[LocationService] 缓存进度: \(cachedBatchCount)/\(cachedPhotos.count) (\(Int(Double(cachedBatchCount) / Double(cachedPhotos.count) * 100))%)")
            
            // Periodic UI refresh after each batch
            onRefreshNeeded?()
            
            // Tiny yield to keep UI responsive
            try? await Task.sleep(nanoseconds: 1_000_000) // 1ms
        }
        
        // Step 5: Process uncached photos (needs API calls with delays)
        if !uncachedPhotos.isEmpty {
            print("[LocationService] 开始处理需要API调用的照片...")
        }
        var apiCallIndex = 0
        for photoInfo in uncachedPhotos {
            guard !isCancelled else { break }
            
            await geocodePhotoWithAPI(photoInfo, modelContext: modelContext)
            processedCount += 1
            apiCallIndex += 1
            
            // Print progress every 10 API calls or at the end
            if apiCallIndex % 10 == 0 || apiCallIndex == uncachedPhotos.count {
                print("[LocationService] API进度: \(apiCallIndex)/\(uncachedPhotos.count) (\(Int(Double(apiCallIndex) / Double(uncachedPhotos.count) * 100))%)")
            }
            
            // Periodic refresh for UI updates
            if processedCount % refreshBatchSize == 0 {
                onRefreshNeeded?()
            }
        }
        
        // Final refresh
        print("[LocationService] ✅ 处理完成: 总计 \(totalCount), 缓存命中 \(skippedCount), API调用 \(geocodeCallCount)")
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
    
    /// Build a cache map for O(1) lookup of already-geocoded regions
    /// Key: "roundedLat,roundedLon" -> Value: city name (empty string = no location)
    @MainActor
    private func buildCacheMap(modelContext: ModelContext) async -> [String: String] {
        let completedStatus = GeocodeStatus.completed.rawValue
        let noLocationStatus = GeocodeStatus.noLocation.rawValue
        
        let descriptor = FetchDescriptor<PhotoLocationIndex>(
            predicate: #Predicate {
                $0.geocodeStatusRaw == completedStatus || $0.geocodeStatusRaw == noLocationStatus
            }
        )
        
        let existingIndexes = (try? modelContext.fetch(descriptor)) ?? []
        
        var cacheMap: [String: String] = [:]
        for index in existingIndexes {
            let key = "\(index.roundedLatitude),\(index.roundedLongitude)"
            if cacheMap[key] == nil {
                cacheMap[key] = index.locationName ?? ""
            }
        }
        
        return cacheMap
    }
    
    /// Process a photo that has a cache hit (no API call needed)
    @MainActor
    private func processCachedPhoto(
        _ photoInfo: (id: String, location: CLLocation),
        cacheMap: [String: String],
        modelContext: ModelContext
    ) async {
        let photoId = photoInfo.id
        let location = photoInfo.location
        let lat = location.coordinate.latitude
        let lon = location.coordinate.longitude
        let roundedLat = lat.roundedTo(places: 0)
        let roundedLon = lon.roundedTo(places: 0)
        let cacheKey = "\(roundedLat),\(roundedLon)"
        
        guard let cachedCityName = cacheMap[cacheKey] else { return }
        
        let index = PhotoLocationIndex(
            photoIdentifier: photoId,
            latitude: lat,
            longitude: lon
        )
        index.locationName = cachedCityName.isEmpty ? nil : cachedCityName
        index.geocodeStatus = cachedCityName.isEmpty ? .noLocation : .completed
        index.processedAt = Date()
        print("[LocationService] 📝 Insert PhotoLocationIndex (cached): \(photoId), city: \(cachedCityName)")
        modelContext.insert(index)
        
        // Update LocationData count
        if !cachedCityName.isEmpty {
            await updateLocationData(
                name: cachedCityName,
                latitude: lat,
                longitude: lon,
                modelContext: modelContext
            )
        }
        
        do {
            try modelContext.save()
        } catch {
            print("[LocationService] ❌ Save error (cached): \(error)")
        }
        skippedCount += 1
    }
    
    /// Process a photo that requires an API call
    @MainActor
    private func geocodePhotoWithAPI(
        _ photoInfo: (id: String, location: CLLocation),
        modelContext: ModelContext
    ) async {
        let photoId = photoInfo.id
        let location = photoInfo.location
        let lat = location.coordinate.latitude
        let lon = location.coordinate.longitude
        
        geocodeCallCount += 1
        
        let index = PhotoLocationIndex(
            photoIdentifier: photoId,
            latitude: lat,
            longitude: lon
        )
        index.geocodeStatus = .processing
        print("[LocationService] 📝 Insert PhotoLocationIndex (API geocodePhotoWithAPI): \(photoId)")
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
                
                print("[LocationService] 🗺️ 发现新位置: \(cityName) (坐标: \(String(format: "%.2f", lat)), \(String(format: "%.2f", lon)))")
                
                // Update or create LocationData for this city
                await updateLocationData(
                    name: cityName,
                    latitude: lat,
                    longitude: lon,
                    modelContext: modelContext
                )
                
                // Reset interval on success (match Easy project)
                intervalTime = 0.5
            } else {
                index.geocodeStatus = .noLocation
                index.processedAt = Date()
                print("[LocationService] ⚠️ 无法解析位置 (坐标: \(String(format: "%.2f", lat)), \(String(format: "%.2f", lon)))")
            }
        } catch {
            handleGeocodeError(error, for: index)
            let nsError = error as NSError
            if nsError.domain == kCLErrorDomain && nsError.code == 8 {
                // Error 8 is "geocodeFoundNoResult" - not a real error, just no result for this location
                print("[LocationService] ⚠️ 无法解析位置 (坐标: \(String(format: "%.2f", lat)), \(String(format: "%.2f", lon))) - 无结果")
            } else {
                print("[LocationService] ❌ 地理编码错误: \(error.localizedDescription) (code: \(nsError.code), 下次间隔: \(intervalTime)s)")
            }
        }
        
        do {
            try modelContext.save()
            print("[LocationService] ✅ Save success (geocodePhotoWithAPI): \(photoId)")
        } catch {
            print("[LocationService] ❌ Save error (API): \(error)")
        }
        
        // Wait before next request to respect API limits
        try? await Task.sleep(nanoseconds: UInt64(intervalTime * 1_000_000_000))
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
        let roundedLat = lat.roundedTo(places: 0)
        let roundedLon = lon.roundedTo(places: 0)
        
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
            print("[LocationService] 📝 Insert PhotoLocationIndex (cache hit): \(photoId), city: \(cachedCityName)")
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
            
            do {
                try modelContext.save()
                print("[LocationService] ✅ Save success (cache hit): \(photoId)")
            } catch {
                print("[LocationService] ❌ Save error (cache hit): \(error)")
            }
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
        print("[LocationService] 📝 Insert PhotoLocationIndex (API processPhotoOptimized): \(photoId)")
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
        
        do {
            try modelContext.save()
            print("[LocationService] ✅ Save success (processPhotoOptimized): \(photoId)")
        } catch {
            print("[LocationService] ❌ Save error (processPhotoOptimized): \(error)")
        }
        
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
            print("[LocationService] 📝 Update LocationData: \(name), count: \(existingLocation.photoCount)")
        } else {
            let newLocation = LocationData(
                name: name,
                latitude: latitude,
                longitude: longitude
            )
            newLocation.photoCount = 1
            print("[LocationService] 📝 Insert LocationData: \(name)")
            modelContext.insert(newLocation)
        }
    }
    
    /// Handle geocoding errors with exponential backoff (matching Easy project logic)
    private func handleGeocodeError(_ error: Error, for index: PhotoLocationIndex) {
        let nsError = error as NSError
        
        // Check for specific CLError codes
        if nsError.domain == kCLErrorDomain {
            switch CLError.Code(rawValue: nsError.code) {
            case .geocodeFoundNoResult, .geocodeFoundPartialResult:
                // Error 8: No result found - this location cannot be resolved
                // No need to wait, just mark as noLocation and continue
                index.geocodeStatus = .noLocation
                index.processedAt = Date()
                intervalTime = 0  // No delay needed for this type of error
            case .network, .geocodeCanceled:
                // Network issues - use exponential backoff
                index.geocodeStatus = .pending
                if intervalTime < 0.5 {
                    intervalTime = 0.25
                }
                intervalTime = min(intervalTime * 2, 64)
            default:
                // Other errors - use exponential backoff
                index.geocodeStatus = .failed
                index.processedAt = Date()
                if intervalTime < 0.5 {
                    intervalTime = 0.25
                }
                intervalTime = min(intervalTime * 2, 64)
            }
        } else {
            // Non-CLError - use exponential backoff
            index.geocodeStatus = .failed
            index.processedAt = Date()
            if intervalTime < 0.5 {
                intervalTime = 0.25
            }
            intervalTime = min(intervalTime * 2, 64)
        }
    }
}

// MARK: - Array Chunking Extension

extension Array {
    /// Split array into chunks of specified size
    func chunked(into size: Int) -> [[Element]] {
        guard size > 0 else { return [self] }
        return stride(from: 0, to: count, by: size).map {
            Array(self[$0..<Swift.min($0 + size, count)])
        }
    }
}
