# Easy Album - 类型相册 (Type Albums) 实现逻辑

> 本文档详细描述 Easy Album iOS 应用中"类型"相册的实现逻辑，供无代码库访问权限的开发者理解和参考实现。

---

## 1. 概述

"类型"（Type Albums）是基于 iOS Photos 框架的**智能相册**（Smart Albums）功能实现的分类系统。它通过查询系统预定义的 `PHAssetCollectionSubtype` 来获取收藏、截图、Live Photos 等特殊类型的照片集合。

### 核心特点

- **数据来源**: 直接从 iOS Photos 框架实时获取，非本地存储
- **无需持久化**: 每次应用启动时重新查询，因为系统会自动维护这些智能相册
- **双向关联**: 既有相册级别的 `typeDictionary`，也有照片级别的 `types` 属性

---

## 2. 数据结构设计

### 2.1 相册类型枚举

```swift
enum AlbumType {
    case thing      // CoreML 模型识别的物品分类
    case location   // 地理位置相册
    case custom     // 用户自定义相册
    case local      // 本地相册（如系统相册）
    case similar    // 相似照片
    case type       // 系统类型相册 <-- 本文档关注的类型
}
```

### 2.2 相册模型

```swift
class Album {
    var photos: [Photo]        // 该相册包含的照片列表
    var type: AlbumType        // 相册类型，此处为 .type
    var name: String           // 本地化的相册名称（如"收藏"、"Live Photos"）
    var properties: [AlbumProperty]
    var createTime: Date?
    
    var key: String { name }   // 使用名称作为唯一标识
}
```

### 2.3 照片模型中的类型标记

```swift
class Photo {
    let asset: PHAsset         // Photos 框架的资产对象
    
    var id: String { asset.localIdentifier }
    
    /// 系统类型标签列表
    /// 一张照片可能同时属于多个类型（如既是收藏又是 Live Photo）
    @Published var types: [String] = []
    
    // ... 其他属性
}
```

### 2.4 全局存储

```swift
// 在 PhotoDataManager 单例中
class PhotoDataManager {
    static let shared = PhotoDataManager()
    
    /// 所有已识别的类型相册，按名称索引
    /// Key: 本地化名称（如"收藏"）, Value: Album 对象
    private(set) var typeDictionary = [String: Album]()
    
    /// 所有照片
    var alls: [Photo]
}
```

---

## 3. 类型相册定义

### 3.1 当前支持的类型

| PHAssetCollectionSubtype | 中文名称 | 英文注释 |
|--------------------------|----------|----------|
| `.smartAlbumScreenshots` | 屏幕截图 | Screenshots |
| `.smartAlbumFavorites` | 收藏 | Favorites |
| `.smartAlbumRAW` | Raw | RAW photos |
| `.smartAlbumPanoramas` | 全景 | Panoramas |
| `.smartAlbumVideos` | 视频 | Videos |
| `.smartAlbumLivePhotos` | Live Photos | Live Photos |
| `.smartAlbumBursts` | 连拍 | Bursts |
| `.smartAlbumSlomoVideos` | 慢动作视频 | Slomo Videos |
| `.smartAlbumTimelapses` | 慢快门 | Timelapses |
| `.smartAlbumSelfPortraits` | 自画像 | Self Portraits (前置摄像头) |
| `.smartAlbumAnimated` | 动态照片 | Animated (GIF) |
| `.smartAlbumCinematic` | 电影 | Cinematic mode |
| `.smartAlbumRecentlyAdded` | 最近添加 | Recently Added |
| `.smartAlbumSpatial` | 空间照片 | Spatial (iOS 18+, Vision Pro) |

### 3.2 类型定义数据结构

```swift
// (PHAssetCollectionSubtype, 本地化Key, 注释)
let albumTypes: [(PHAssetCollectionSubtype, String, String)] = [
    (.smartAlbumScreenshots, "屏幕截图", "Screenshots album name"),
    (.smartAlbumFavorites, "收藏", "Favorites album name"),
    (.smartAlbumRAW, "Raw", "Raw photos album name"),
    // ... 其他类型
]
```

---

## 4. 核心实现流程

### 4.1 识别流程图

```
┌─────────────────────────────────────────────────────────────────┐
│                    App 启动 / 照片库变更                          │
└─────────────────────────────────────────────────────────────────┘
                                │
                                ▼
┌─────────────────────────────────────────────────────────────────┐
│  Step 1: 定义类型列表 albumTypes                                  │
│  - 包含 PHAssetCollectionSubtype、本地化Key、注释                   │
└─────────────────────────────────────────────────────────────────┘
                                │
                                ▼
┌─────────────────────────────────────────────────────────────────┐
│  Step 2: 获取每种类型的资产 ID 集合                                 │
│  - 遍历 albumTypes，调用 assetsLocalIdentifier(with:)              │
│  - 使用 PHAssetCollection.fetchAssetCollections() 查询智能相册     │
│  - 使用 PHAsset.fetchAssets(in:options:) 获取照片                  │
│  - 存储到 albumIdSets: [PHAssetCollectionSubtype: Set<String>]    │
└─────────────────────────────────────────────────────────────────┘
                                │
                                ▼
┌─────────────────────────────────────────────────────────────────┐
│  Step 3: 匹配照片到类型                                           │
│  - 遍历 alls (所有照片)                                           │
│  - 检查 photo.id 是否在各类型的 ID 集合中                           │
│  - 匹配成功: 添加到 albumPhotos[subtype]                           │
│  - 同时将类型名称添加到 photo.types 数组                            │
└─────────────────────────────────────────────────────────────────┘
                                │
                                ▼
┌─────────────────────────────────────────────────────────────────┐
│  Step 4: 创建 Album 对象并存储                                    │
│  - 过滤空相册（photos.isEmpty）                                    │
│  - 创建 Album(photos:, name:, type: .type)                       │
│  - 存储到 typeDictionary[name] = album                           │
└─────────────────────────────────────────────────────────────────┘
                                │
                                ▼
┌─────────────────────────────────────────────────────────────────┐
│  Step 5: 发送通知                                                │
│  - NotificationCenter.post(name: .typeAlbumsLoaded)              │
│  - UI 监听此通知并刷新界面                                          │
└─────────────────────────────────────────────────────────────────┘
```

### 4.2 核心代码实现

#### 4.2.1 主识别方法

```swift
fileprivate func recognizeTypeAlbum() {
    log.info("Recognize photos by photo type")
    
    // Step 1: 定义类型列表
    let albumTypes: [(PHAssetCollectionSubtype, String, String)] = [
        (.smartAlbumScreenshots, "屏幕截图", "Screenshots album name"),
        (.smartAlbumFavorites, "收藏", "Favorites album name"),
        (.smartAlbumRAW, "Raw", "Raw photos album name"),
        (.smartAlbumPanoramas, "全景", "Panoramas album name"),
        (.smartAlbumVideos, "视频", "Videos album name"),
        (.smartAlbumLivePhotos, "Live Photos", "Live Photos album name"),
        (.smartAlbumBursts, "连拍", "Bursts album name"),
        (.smartAlbumSlomoVideos, "慢动作视频", "Slomo Videos album name"),
        (.smartAlbumTimelapses, "慢快门", "Timelapses album name"),
        (.smartAlbumSelfPortraits, "自画像", "Self Portraits album name"),
        (.smartAlbumAnimated, "动态照片", "Animated Photos album name"),
        (.smartAlbumCinematic, "电影", "Cinematic album name"),
        (.smartAlbumRecentlyAdded, "最近添加", "Recently Added album name"),
    ]
    
    // Step 2: 获取每种类型的资产 ID 集合
    var albumIdSets: [PHAssetCollectionSubtype: Set<String>] = [:]
    for (subtype, _, _) in albumTypes {
        albumIdSets[subtype] = assetsLocalIdentifier(with: subtype)
    }
    
    // iOS 18+ 特殊处理：空间照片
    if #available(iOS 18, *) {
        albumIdSets[.smartAlbumSpatial] = assetsLocalIdentifier(with: .smartAlbumSpatial)
    }
    
    // 初始化照片数组
    var albumPhotos: [PHAssetCollectionSubtype: [Photo]] = [:]
    for subtype in albumIdSets.keys {
        albumPhotos[subtype] = []
    }
    
    // Step 3: 匹配照片到类型
    PhotoDataManager.shared.alls.forEach { photo in
        for (subtype, ids) in albumIdSets {
            if ids.contains(photo.id) {
                albumPhotos[subtype]?.append(photo)
                
                // 同时将类型名称存储到照片的 types 属性中
                if let typeInfo = albumTypes.first(where: { $0.0 == subtype }) {
                    let typeName = NSLocalizedString(typeInfo.1, comment: typeInfo.2)
                    if !photo.types.contains(typeName) {
                        photo.types.append(typeName)
                    }
                }
            }
        }
    }
    
    // Step 4: 创建 Album 对象并存储
    for (subtype, key, comment) in albumTypes {
        if let photos = albumPhotos[subtype], !photos.isEmpty {
            let name = NSLocalizedString(key, comment: comment)
            typeDictionary[name] = Album(photos: photos, name: name, type: .type)
        }
    }
    
    // iOS 18+ 空间照片特殊处理
    if #available(iOS 18, *) {
        if let photos = albumPhotos[.smartAlbumSpatial], !photos.isEmpty {
            let name = NSLocalizedString("空间照片", comment: "Spatial Photos album name")
            typeDictionary[name] = Album(photos: photos, name: name, type: .type)
            for photo in photos {
                if !photo.types.contains(name) {
                    photo.types.append(name)
                }
            }
        }
    }
    
    // Step 5: 发送通知
    DispatchQueue.main.async {
        NotificationCenter.default.post(name: .typeAlbumsLoaded, object: nil)
    }
}
```

#### 4.2.2 获取智能相册资产 ID

```swift
private func assetsLocalIdentifier(with type: PHAssetCollectionSubtype) -> Set<String> {
    var localIdentifiers = Set<String>()
    
    // 获取指定类型的智能相册集合
    let collections = PHAssetCollection.fetchAssetCollections(
        with: .smartAlbum, 
        subtype: type, 
        options: nil
    )
    
    // 过滤条件：只获取图片类型
    let optionsToFilterImage = PHFetchOptions()
    optionsToFilterImage.predicate = NSPredicate(
        format: "mediaType = %d", 
        PHAssetMediaType.image.rawValue
    )
    
    // 遍历相册集合，收集所有资产 ID
    collections.enumerateObjects { collection, _, _ in
        PHAsset.fetchAssets(in: collection, options: optionsToFilterImage)
            .enumerateObjects { asset, _, _ in
                localIdentifiers.insert(asset.localIdentifier)
            }
    }
    
    return localIdentifiers
}
```

---

## 5. UI 集成

### 5.1 界面展示

类型相册在主界面的第 4 个 Tab 中展示：

```swift
// EasyViewController.swift
case 3:  // 第 4 个 Tab
    albums = PhotoDataManager.shared.typeDictionary.map { $0.value }
```

Tab 标题：
```swift
case 3:
    view.label.text = NSLocalizedString("type", comment: "Tab title for type view")
```

### 5.2 通知监听

UI 层监听类型相册加载完成通知以刷新界面：

```swift
NotificationCenter.default.publisher(for: .typeAlbumsLoaded)
    .receive(on: DispatchQueue.main)
    .sink { [weak self] _ in
        self?.pageCollectionView.reloadData()
    }
    .store(in: &bag)
```

### 5.3 搜索集成

类型相册也纳入全局搜索范围：

```swift
// SearchViewController.swift
allAlbums.append(contentsOf: PhotoDataManager.shared.typeDictionary.values)
```

---

## 6. 扩展更多类型的可能性

### 6.1 可添加的系统智能相册类型

以下是 `PHAssetCollectionSubtype` 中尚未使用的类型：

| PHAssetCollectionSubtype | 说明 | 建议 |
|--------------------------|------|------|
| `.smartAlbumDepthEffect` | 景深效果/人像模式照片 | 推荐添加 |
| `.smartAlbumUserLibrary` | 用户完整媒体库 | 不推荐（与 alls 重复） |
| `.smartAlbumGeneric` | 通用类型 | 不推荐（过于宽泛） |
| `.smartAlbumAllHidden` | 隐藏照片 | 需考虑隐私问题 |
| `.smartAlbumLongExposures` | 长曝光照片 | 推荐添加 |

### 6.2 基于 PHAssetMediaSubtype 的细粒度分类

除了智能相册，还可以通过检查 `PHAsset.mediaSubtypes` 进行更细粒度的分类：

```swift
// PHAssetMediaSubtype 选项
.photoHDR              // HDR 照片
.photoScreenshot       // 截图
.photoPanorama         // 全景
.photoDepthEffect      // 人像模式
.photoLive             // Live Photo
.videoHighFrameRate    // 高帧率视频
.videoTimelapse        // 延时摄影
.videoCinematic        // 电影效果
```

示例实现：

```swift
func recognizeByMediaSubtype() {
    let hdrPhotos = alls.filter { 
        $0.asset.mediaSubtypes.contains(.photoHDR) 
    }
    if !hdrPhotos.isEmpty {
        typeDictionary["HDR"] = Album(photos: hdrPhotos, name: "HDR", type: .type)
    }
}
```

### 6.3 扩展步骤

1. **添加类型定义**: 在 `albumTypes` 数组中添加新的元组
   ```swift
   (.smartAlbumDepthEffect, "人像", "Portrait mode photos"),
   ```

2. **添加本地化字符串**: 在 `Localizable.strings` 中添加对应翻译

3. **处理 iOS 版本兼容**: 如需使用新 API，添加 `#available` 检查
   ```swift
   if #available(iOS 18, *) {
       albumIdSets[.smartAlbumSpatial] = assetsLocalIdentifier(with: .smartAlbumSpatial)
   }
   ```

4. **考虑空相册过滤**: 确保只有非空相册才创建 Album 对象

---

## 7. 与其他分类系统的对比

| 分类类型 | 数据来源 | 是否持久化 | 更新时机 |
|----------|----------|------------|----------|
| **类型 (Type)** | Photos 智能相册 | 否 | 每次启动 |
| 事物 (Thing) | CoreML 模型识别 | 是 (SQLite) | 新照片导入时 |
| 地点 (Location) | 反向地理编码 | 是 (SQLite) | 新照片导入时 |
| 自定义 (Custom) | 用户创建 | 是 (SQLite) | 用户操作时 |
| 相似 (Similar) | 图像相似度算法 | 否 | 按需计算 |

---

## 8. 注意事项

### 8.1 性能考虑

- 类型识别在后台线程执行
- 使用 `Set<String>` 存储 ID 以优化查找性能 O(1)
- 对于大型照片库，考虑分批处理

### 8.2 权限要求

需要 Photos 框架访问权限：

```swift
PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
    // 处理授权状态
}
```

### 8.3 照片库变更监听

当用户在系统相册中修改照片（如添加收藏）时，需要重新识别：

```swift
PHPhotoLibrary.shared().register(self as PHPhotoLibraryChangeObserver)

func photoLibraryDidChange(_ changeInstance: PHChange) {
    // 重新执行 recognizeTypeAlbum()
}
```

---

## 9. 快速参考

### 关键 API

```swift
// 获取智能相册
PHAssetCollection.fetchAssetCollections(with: .smartAlbum, subtype: .smartAlbumFavorites, options: nil)

// 获取相册中的照片
PHAsset.fetchAssets(in: collection, options: options)

// 检查资产子类型
asset.mediaSubtypes.contains(.photoLive)
```

### 文件位置参考

| 功能 | 文件 |
|------|------|
| AlbumType 枚举 | `Core/Model/Album.swift` |
| Photo.types 属性 | `Core/Model/Photo.swift` |
| recognizeTypeAlbum() | `Core/PhotoData/PhotoDataManager.swift` |
| UI 展示 | `Module/Easy/EasyViewController.swift` |

---

*文档版本: 1.0 | 最后更新: 2026-01-29*
