# 自定义相册设计文档

本文档描述如何在 EasySwiftUI 中实现自定义相册管理功能，参考 easy 项目的实现。

---

## 1. 功能概述

自定义相册管理允许用户创建、编辑和删除相册，以及向相册中添加或移除照片。

### 功能点
- 创建新相册
- 删除相册
- 添加照片到相册
- 从相册移除照片
- 相册列表展示

---

## 2. Easy 项目实现分析

### 2.1 数据模型

```swift
// easy/Core/Model/Album.swift
enum AlbumType {
    case thing      // 标签相册
    case location   // 地点相册
    case custom     // 自定义相册
    case local      // 系统本地相册
    case similar    // 相似照片
    case type       // 类型相册
}

class Album {
    var photos: [Photo]
    var type: AlbumType
    var name: String
    var properties: [AlbumProperty]
    var createTime: Date?
    
    var key: String { name }
}

// 自定义相册配置
struct NewAlbum: Codable {
    var name: String
    var thingsChoice: [String]?      // 选择的标签
    var locationChoice: [String]?    // 选择的地点
    var beginTime: Date?             // 时间范围开始
    var endTime: Date?               // 时间范围结束
}
```

### 2.2 数据库表

```swift
// easy/Core/DataBase/Table/CustomAlbumTable.swift
class CustomAlbumTable {
    let table = Table("CustomAlbumTable")
    let id = SQLite.Expression<Int64>("id")
    let locations = SQLite.Expression<String?>("locations")   // 地点条件 (JSON)
    let things = SQLite.Expression<String?>("things")         // 标签条件 (JSON)
    let name = SQLite.Expression<String>("name")              // 相册名称
    let startDate = SQLite.Expression<Date?>("startDate")     // 开始日期
    let endDate = SQLite.Expression<Date?>("endDate")         // 结束日期
}
```

### 2.3 AlbumHelper

```swift
// easy/Util/AlbumHelper.swift
class AlbumHelper {
    // 创建相册
    static func create(asset name: String, callBack: @escaping (Bool) -> Void) {
        PHPhotoLibrary.shared().performChanges({
            PHAssetCollectionChangeRequest.creationRequestForAssetCollection(withTitle: name)
        }) { isSuccess, _ in
            callBack(isSuccess)
        }
    }
    
    // 删除相册
    static func delete(asset assetAlbum: PHAssetCollection, callBack: @escaping (Bool) -> Void) {
        PHPhotoLibrary.shared().performChanges({
            PHAssetCollectionChangeRequest.deleteAssetCollections([assetAlbum] as NSFastEnumeration)
        }) { isSuccess, _ in
            callBack(isSuccess)
        }
    }
    
    // 查找相册
    static func findAlbum(with albumName: String) -> PHAssetCollection? {
        let list = PHAssetCollection.fetchAssetCollections(with: .album, subtype: .any, options: nil)
        var result: PHAssetCollection?
        list.enumerateObjects { album, _, stop in
            if albumName == album.localizedTitle {
                result = album
                stop.initialize(to: true)
            }
        }
        return result
    }
    
    // 添加照片到相册
    static func saveAsset(_ assetAlbum: PHAssetCollection, with assets: [PHAsset], callBack: @escaping (Bool) -> Void) {
        PHPhotoLibrary.shared().performChanges({
            let albumChangeRequest = PHAssetCollectionChangeRequest(for: assetAlbum)
            albumChangeRequest?.addAssets(assets as NSFastEnumeration)
        }, completionHandler: { isSuccess, _ in
            callBack(isSuccess)
        })
    }
    
    // 创建并添加照片
    static func createAndSave(_ albumName: String, with assets: [PHAsset], callBack: ((Bool) -> Void)?) {
        guard let assetAlbum = Self.findAlbum(with: albumName) else {
            // 相册不存在，先创建
            Self.create(asset: albumName) { isSuccess in
                if isSuccess {
                    Self.createAndSave(albumName, with: assets, callBack: callBack)
                } else {
                    callBack?(false)
                }
            }
            return
        }
        Self.saveAsset(assetAlbum, with: assets) { isSuccess in
            callBack?(isSuccess)
        }
    }
    
    // 新建相册 Alert
    static func showNewLocalAlert(callBack: ((String?) -> Void)?) -> UIAlertController {
        let alertController = UIAlertController(
            title: "输入相册名称",
            message: "创建系统本地相册",
            preferredStyle: .alert
        )
        
        alertController.addTextField { textfield in
            textfield.placeholder = "相册名称"
        }
        
        alertController.addAction(UIAlertAction(title: "取消", style: .cancel))
        
        alertController.addAction(UIAlertAction(title: "创建", style: .default) { _ in
            guard let nameStr = alertController.textFields![0].text else {
                callBack?(nil)
                return
            }
            create(asset: nameStr) { isSuccess in
                callBack?(isSuccess ? nameStr : nil)
            }
        })
        
        return alertController
    }
}
```

---

## 3. EasySwiftUI 实现方案

### 3.1 文件结构
```
Features/CustomAlbum/
├── Views/
│   ├── CreateAlbumView.swift
│   └── AlbumPickerView.swift
├── ViewModels/
│   └── CustomAlbumViewModel.swift
└── Services/
    └── AlbumService.swift
```

### 3.2 AlbumService

```swift
// Features/CustomAlbum/Services/AlbumService.swift
import Photos

actor AlbumService {
    
    // MARK: - Create Album
    
    func createAlbum(name: String) async throws -> PHAssetCollection {
        var placeholder: PHObjectPlaceholder?
        
        try await PHPhotoLibrary.shared().performChanges {
            let request = PHAssetCollectionChangeRequest.creationRequestForAssetCollection(withTitle: name)
            placeholder = request.placeholderForCreatedAssetCollection
        }
        
        guard let placeholder,
              let collection = PHAssetCollection.fetchAssetCollections(
                withLocalIdentifiers: [placeholder.localIdentifier],
                options: nil
              ).firstObject else {
            throw AlbumError.creationFailed
        }
        
        return collection
    }
    
    // MARK: - Delete Album
    
    func deleteAlbum(_ collection: PHAssetCollection) async throws {
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetCollectionChangeRequest.deleteAssetCollections([collection] as NSFastEnumeration)
        }
    }
    
    // MARK: - Add Photos
    
    func addPhotos(_ assets: [PHAsset], to collection: PHAssetCollection) async throws {
        try await PHPhotoLibrary.shared().performChanges {
            guard let request = PHAssetCollectionChangeRequest(for: collection) else {
                return
            }
            request.addAssets(assets as NSFastEnumeration)
        }
    }
    
    // MARK: - Remove Photos
    
    func removePhotos(_ assets: [PHAsset], from collection: PHAssetCollection) async throws {
        try await PHPhotoLibrary.shared().performChanges {
            guard let request = PHAssetCollectionChangeRequest(for: collection) else {
                return
            }
            request.removeAssets(assets as NSFastEnumeration)
        }
    }
    
    // MARK: - Find Album
    
    func findAlbum(named name: String) -> PHAssetCollection? {
        let collections = PHAssetCollection.fetchAssetCollections(
            with: .album,
            subtype: .any,
            options: nil
        )
        
        var result: PHAssetCollection?
        collections.enumerateObjects { collection, _, stop in
            if collection.localizedTitle == name {
                result = collection
                stop.pointee = true
            }
        }
        
        return result
    }
    
    // MARK: - Create and Add
    
    func createAndAddPhotos(albumName: String, assets: [PHAsset]) async throws {
        let collection: PHAssetCollection
        
        if let existing = findAlbum(named: albumName) {
            collection = existing
        } else {
            collection = try await createAlbum(name: albumName)
        }
        
        try await addPhotos(assets, to: collection)
    }
}

enum AlbumError: LocalizedError {
    case creationFailed
    case deletionFailed
    case addPhotosFailed
    case notFound
    
    var errorDescription: String? {
        switch self {
        case .creationFailed: return "无法创建相册"
        case .deletionFailed: return "无法删除相册"
        case .addPhotosFailed: return "无法添加照片"
        case .notFound: return "相册不存在"
        }
    }
}
```

### 3.3 CreateAlbumView

```swift
// Features/CustomAlbum/Views/CreateAlbumView.swift
import SwiftUI
import Photos

struct CreateAlbumView: View {
    @Environment(\.dismiss) private var dismiss
    
    @State private var albumName = ""
    @State private var isCreating = false
    @State private var error: AlbumError?
    
    let selectedAssets: [PHAsset]
    let onCreated: ((PHAssetCollection) -> Void)?
    
    private let albumService = AlbumService()
    
    init(selectedAssets: [PHAsset] = [], onCreated: ((PHAssetCollection) -> Void)? = nil) {
        self.selectedAssets = selectedAssets
        self.onCreated = onCreated
    }
    
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("相册名称", text: $albumName)
                        .textInputAutocapitalization(.never)
                }
                
                if !selectedAssets.isEmpty {
                    Section {
                        Text("将添加 \(selectedAssets.count) 张照片到新相册")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("新建相册")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("创建") {
                        createAlbum()
                    }
                    .disabled(albumName.trimmingCharacters(in: .whitespaces).isEmpty || isCreating)
                }
            }
            .disabled(isCreating)
            .overlay {
                if isCreating {
                    ProgressView()
                }
            }
            .alert("创建失败", isPresented: .constant(error != nil)) {
                Button("确定") {
                    error = nil
                }
            } message: {
                if let error {
                    Text(error.localizedDescription)
                }
            }
        }
    }
    
    private func createAlbum() {
        let name = albumName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        
        isCreating = true
        
        Task {
            do {
                if selectedAssets.isEmpty {
                    let collection = try await albumService.createAlbum(name: name)
                    await MainActor.run {
                        onCreated?(collection)
                        dismiss()
                    }
                } else {
                    try await albumService.createAndAddPhotos(albumName: name, assets: selectedAssets)
                    await MainActor.run {
                        dismiss()
                    }
                }
            } catch let albumError as AlbumError {
                await MainActor.run {
                    error = albumError
                    isCreating = false
                }
            } catch {
                await MainActor.run {
                    self.error = .creationFailed
                    isCreating = false
                }
            }
        }
    }
}
```

### 3.4 AlbumPickerView (选择已有相册)

```swift
// Features/CustomAlbum/Views/AlbumPickerView.swift
import SwiftUI
import Photos

struct AlbumPickerView: View {
    @Environment(\.dismiss) private var dismiss
    
    @State private var albums: [AlbumItem] = []
    @State private var isLoading = true
    @State private var isAdding = false
    
    let selectedAssets: [PHAsset]
    let onComplete: (() -> Void)?
    
    private let albumService = AlbumService()
    
    var body: some View {
        NavigationStack {
            List {
                if isLoading {
                    ProgressView()
                } else if albums.isEmpty {
                    Text("没有可用的相册")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(albums) { album in
                        Button {
                            addToAlbum(album)
                        } label: {
                            HStack {
                                Text(album.name)
                                Spacer()
                                Text("\(album.count)")
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .disabled(isAdding)
                    }
                }
            }
            .navigationTitle("添加到相册")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .primaryAction) {
                    NavigationLink {
                        CreateAlbumView(selectedAssets: selectedAssets) { _ in
                            dismiss()
                            onComplete?()
                        }
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .task {
                await loadAlbums()
            }
        }
    }
    
    private func loadAlbums() async {
        let collections = PHAssetCollection.fetchAssetCollections(
            with: .album,
            subtype: .any,
            options: nil
        )
        
        var items: [AlbumItem] = []
        collections.enumerateObjects { collection, _, _ in
            let count = PHAsset.fetchAssets(in: collection, options: nil).count
            items.append(AlbumItem(
                identifier: collection.localIdentifier,
                name: collection.localizedTitle ?? "未命名",
                count: count,
                collection: collection
            ))
        }
        
        await MainActor.run {
            albums = items.sorted { $0.name < $1.name }
            isLoading = false
        }
    }
    
    private func addToAlbum(_ album: AlbumItem) {
        isAdding = true
        
        Task {
            do {
                try await albumService.addPhotos(selectedAssets, to: album.collection)
                await MainActor.run {
                    dismiss()
                    onComplete?()
                }
            } catch {
                await MainActor.run {
                    isAdding = false
                }
            }
        }
    }
}

struct AlbumItem: Identifiable {
    let id = UUID()
    let identifier: String
    let name: String
    let count: Int
    let collection: PHAssetCollection
}
```

### 3.5 在选择模式工具栏中使用

```swift
// 在 PhotoGridView 的选择模式工具栏中添加
.toolbar {
    if isSelectionMode && !selectedAssets.isEmpty {
        ToolbarItemGroup(placement: .bottomBar) {
            // 添加到相册按钮
            Button {
                showAlbumPicker = true
            } label: {
                VStack {
                    Image(systemName: "plus.rectangle.on.folder")
                    Text("添加到相册")
                        .font(.caption2)
                }
            }
            
            Spacer()
            
            // 其他操作...
        }
    }
}
.sheet(isPresented: $showAlbumPicker) {
    AlbumPickerView(selectedAssets: Array(selectedAssets)) {
        // 添加完成后的操作
        clearSelection()
    }
}
```

---

## 4. 注意事项

### 4.1 权限要求
- 需要 `PHPhotoLibraryUsageDescription`
- 需要读写权限 `.readWrite`

### 4.2 错误处理
- 相册名称不能为空
- 相册名称可能重复
- 删除相册需要用户确认

### 4.3 UI/UX
- 创建/删除操作应显示加载状态
- 成功/失败应给予反馈
- 删除操作应有确认弹窗

---

## 5. 参考文件

- `temp_easy_ref/AlbumHelper.swift`
- `temp_easy_ref/CustomAlbumTable.swift`
- `temp_easy_ref/Album.swift`
