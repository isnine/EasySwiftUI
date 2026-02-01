# LocationAlbum 设计文档

本文档描述如何在 EasySwiftUI 中实现地点相册功能，参考 easy 项目的实现。

---

## 1. 功能概述

地点相册根据照片的 GPS 信息自动将照片按拍摄地点分组。

### 功能点
- 反向地理编码 (坐标 → 地名)
- 地点相册列表展示
- 地点-照片关联存储
- 后台批量处理

---

## 2. Easy 项目实现分析

### 2.1 数据库表结构

#### LocationTable (地点表)
```swift
// easy/Core/DataBase/Table/LocationTable.swift
class LocationTable {
    let table = Table("LocationTable")
    let id = SQLite.Expression<Int64>("id")
    let name = SQLite.Expression<String>("name")  // 地点名称 (unique)
}
```

#### LocationIndexTable (地点索引表)
```swift
// easy/Core/DataBase/Table/LocationIndexTable.swift
class LocationIndexTable {
    let table = Table("LocationIndexTable")
    let localIdentifier = SQLite.Expression<String>("localIdentifier")  // 照片ID (主键)
    let location_id = SQLite.Expression<Int64?>("location_id")          // 外键关联 LocationTable
    let latitude = SQLite.Expression<Double>("latitude")                 // 纬度
    let longitude = SQLite.Expression<Double>("longitude")               // 经度
}
```

### 2.2 地理编码服务

```swift
// easy/Core/PhotoData/GeocodeLocation.swift
class GeocodeLocation {
    var waitingPhotos = [Photo]()           // 待处理队列
    var intervalTime: TimeInterval = 0.5    // 请求间隔 (防止 API 限制)
    
    private let geocoder = CLGeocoder()
    private let semaphore = DispatchSemaphore(value: 1)
    private let dispatchQueue = DispatchQueue(label: "...", qos: .background)
    private var isGeocoding = false
    
    func startGeocode() {
        guard !isGeocoding else { return }
        isGeocoding = true
        
        dispatchQueue.async { [weak self] in
            while let photo = self.waitingPhotos.first {
                self.semaphore.wait()
                
                // 1. 先查数据库缓存
                if let city = DataBase.shared.queryLocationByGeographic(with: photo) {
                    photo.city = city
                    PhotoDataManager.addLocationAlbum(photo)
                    // 发送通知更新 UI
                    NotificationCenter.default.post(name: .locationAlbumsLoaded, object: nil)
                    self.semaphore.signal()
                }
                // 2. 需要反向地理编码
                else if let location = photo.location {
                    self.reverseGeocode(location, with: photo) {
                        self.semaphore.signal()
                    }
                    // 添加间隔防止 API 限制
                    Thread.sleep(forTimeInterval: self.intervalTime)
                }
                else {
                    self.semaphore.signal()
                }
                
                // 从队列移除
                self.waitingPhotos.removeFirst()
            }
            
            self.isGeocoding = false
        }
    }
    
    private func reverseGeocode(_ location: CLLocation, with photo: Photo, completion: (() -> Void)?) {
        geocoder.reverseGeocodeLocation(location) { placemarks, error in
            if let placemark = placemarks?.first {
                // 优先级: 城市 > 区县 > 国家
                let name = placemark.locality ?? placemark.subLocality ?? placemark.country
                photo.city = name ?? ""
                
                // 存入数据库
                DataBase.shared.insertLocationIndex(with: photo, to: name)
                PhotoDataManager.addLocationAlbum(photo)
                
                // 重置间隔
                self.intervalTime = 0.5
            } else {
                self.handleGeocodeError(error, for: photo)
            }
            completion?()
        }
    }
    
    private func handleGeocodeError(_ error: Error?, for photo: Photo) {
        // 错误码 8 表示无法确定位置，跳过
        if error.debugDescription.contains("8") {
            DataBase.shared.insertLocationIndex(with: photo, to: nil)
            intervalTime = 0
        } else {
            // 指数退避策略
            intervalTime = intervalTime < 0.5 ? 0.25 : intervalTime
        }
        intervalTime *= 2
        intervalTime = min(intervalTime, 64)  // 最大 64 秒
    }
}
```

---

## 3. EasySwiftUI 实现方案

### 3.1 SwiftData 模型

```swift
// Features/LocationAlbum/Models/LocationData.swift
import SwiftData
import CoreLocation

@Model
final class LocationData {
    @Attribute(.unique) var name: String         // 地点名称
    var photoIdentifiers: [String] = []          // 关联的照片 ID 列表
    var latitude: Double?                        // 代表坐标 (可选)
    var longitude: Double?
    var createdAt: Date = Date()
    
    init(name: String) {
        self.name = name
    }
}

@Model
final class PhotoLocationIndex {
    @Attribute(.unique) var photoIdentifier: String  // PHAsset.localIdentifier
    var locationName: String?                        // 地点名称
    var latitude: Double
    var longitude: Double
    var processedAt: Date = Date()
    
    init(photoIdentifier: String, latitude: Double, longitude: Double) {
        self.photoIdentifier = photoIdentifier
        self.latitude = latitude
        self.longitude = longitude
    }
}
```

### 3.2 地理编码服务

```swift
// Features/LocationAlbum/Services/GeocodeService.swift
import CoreLocation

@Observable
final class GeocodeService {
    private(set) var isProcessing = false
    private(set) var progress: Double = 0
    
    private let geocoder = CLGeocoder()
    private var pendingPhotos: [PHAsset] = []
    private var currentTask: Task<Void, Never>?
    
    /// 开始批量地理编码
    func startGeocoding(photos: [PHAsset], modelContext: ModelContext) {
        guard !isProcessing else { return }
        pendingPhotos = photos.filter { $0.location != nil }
        
        currentTask = Task {
            isProcessing = true
            defer { isProcessing = false }
            
            for (index, asset) in pendingPhotos.enumerated() {
                guard !Task.isCancelled else { break }
                
                await processPhoto(asset, modelContext: modelContext)
                progress = Double(index + 1) / Double(pendingPhotos.count)
                
                // 间隔请求，避免 API 限制
                try? await Task.sleep(for: .milliseconds(500))
            }
        }
    }
    
    func cancel() {
        currentTask?.cancel()
        isProcessing = false
    }
    
    private func processPhoto(_ asset: PHAsset, modelContext: ModelContext) async {
        guard let location = asset.location else { return }
        
        // 检查是否已处理
        let identifier = asset.localIdentifier
        let descriptor = FetchDescriptor<PhotoLocationIndex>(
            predicate: #Predicate { $0.photoIdentifier == identifier }
        )
        if let existing = try? modelContext.fetch(descriptor).first {
            return  // 已处理过
        }
        
        // 反向地理编码
        do {
            let placemarks = try await geocoder.reverseGeocodeLocation(location)
            if let placemark = placemarks.first {
                let locationName = placemark.locality 
                    ?? placemark.subLocality 
                    ?? placemark.country 
                    ?? "Unknown"
                
                // 存储索引
                let index = PhotoLocationIndex(
                    photoIdentifier: identifier,
                    latitude: location.coordinate.latitude,
                    longitude: location.coordinate.longitude
                )
                index.locationName = locationName
                modelContext.insert(index)
                
                // 更新或创建地点
                await updateLocationData(name: locationName, photoId: identifier, modelContext: modelContext)
            }
        } catch {
            // 处理错误，可能需要重试
            print("Geocode error: \(error)")
        }
    }
    
    @MainActor
    private func updateLocationData(name: String, photoId: String, modelContext: ModelContext) {
        let descriptor = FetchDescriptor<LocationData>(
            predicate: #Predicate { $0.name == name }
        )
        
        if let existing = try? modelContext.fetch(descriptor).first {
            existing.photoIdentifiers.append(photoId)
        } else {
            let location = LocationData(name: name)
            location.photoIdentifiers = [photoId]
            modelContext.insert(location)
        }
        
        try? modelContext.save()
    }
}
```

### 3.3 ViewModel

```swift
// Features/LocationAlbum/ViewModels/LocationAlbumViewModel.swift
import SwiftData
import Photos

@Observable
final class LocationAlbumViewModel {
    private(set) var albums: [LocationAlbum] = []
    private(set) var isLoading = false
    
    private let modelContext: ModelContext
    
    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }
    
    func loadAlbums() async {
        isLoading = true
        defer { isLoading = false }
        
        let descriptor = FetchDescriptor<LocationData>(
            sortBy: [SortDescriptor(\.name)]
        )
        
        guard let locations = try? modelContext.fetch(descriptor) else { return }
        
        albums = locations.map { location in
            LocationAlbum(
                name: location.name,
                photoIdentifiers: location.photoIdentifiers,
                count: location.photoIdentifiers.count
            )
        }
    }
}

struct LocationAlbum: Identifiable {
    let id = UUID()
    let name: String
    let photoIdentifiers: [String]
    let count: Int
}
```

### 3.4 View

```swift
// Features/LocationAlbum/Views/LocationAlbumView.swift
import SwiftUI

struct LocationAlbumView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var viewModel: LocationAlbumViewModel?
    
    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]
    
    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(viewModel?.albums ?? []) { album in
                    NavigationLink {
                        AlbumPhotoListView(
                            title: album.name,
                            photoIdentifiers: album.photoIdentifiers
                        )
                    } label: {
                        AlbumCardView(
                            title: album.name,
                            count: album.count,
                            coverIdentifier: album.photoIdentifiers.first
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
        }
        .navigationTitle("地点")
        .task {
            viewModel = LocationAlbumViewModel(modelContext: modelContext)
            await viewModel?.loadAlbums()
        }
    }
}
```

---

## 4. 文件结构

```
Features/LocationAlbum/
├── Views/
│   ├── LocationAlbumView.swift
│   └── LocationMapView.swift (可选，地图展示)
├── ViewModels/
│   └── LocationAlbumViewModel.swift
├── Services/
│   └── GeocodeService.swift
└── Models/
    ├── LocationData.swift (SwiftData)
    └── PhotoLocationIndex.swift (SwiftData)
```

---

## 5. 注意事项

### 5.1 API 限制
Apple 的 `CLGeocoder` 有频率限制，需要:
- 添加请求间隔 (建议 500ms+)
- 实现指数退避策略
- 缓存结果避免重复请求

### 5.2 后台处理
- 使用 `BackgroundTaskManager` 支持后台继续处理
- 保存进度，支持断点续传

### 5.3 权限
- 需要定位权限才能访问照片的 GPS 信息
- 照片库权限默认包含位置信息访问

---

## 6. 参考文件

- `temp_easy_ref/LocationTable.swift`
- `temp_easy_ref/LocationIndexTable.swift`
- `temp_easy_ref/GeocodeLocation.swift`
