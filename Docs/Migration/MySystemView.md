# MySystemView 设计文档

本文档描述如何在 EasySwiftUI 中实现个人中心/我的页面，参考 easy 项目的实现。

---

## 1. 功能概述

个人中心页面展示用户的系统相册，并提供新建相册和设置入口。

### 功能点
- 系统相册网格展示
- 新建相册入口
- 设置页面导航
- 相册变更实时更新

---

## 2. Easy 项目实现分析

### 2.1 文件位置
```
easy/Module/My/SwiftUI/Views/MySystemView.swift
```

### 2.2 代码结构

```swift
struct MySystemView: View {
    let photoDataManager: PhotoDataManager
    
    @State private var albums: [Album] = []
    @State private var cancellables = Set<AnyCancellable>()
    
    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
    ]
    
    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(albums, id: \.key) { album in
                    if album.name == "kCreateAlbum" {
                        // 新建相册卡片
                        NewAlbumCardView {
                            presentNewAlbumAlert()
                        }
                    } else {
                        // 普通相册卡片
                        NavigationLink {
                            AlbumPhotoListView(album: album)
                        } label: {
                            AlbumSearchCellView(album: album)
                        }
                    }
                }
            }
            .padding()
        }
        .navigationTitle("系统相册")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    SettingView()
                } label: {
                    Image("nav_item_set")
                }
            }
        }
        .onAppear {
            reloadData()
            subscribeToAlbumChanges()
        }
    }
}
```

### 2.3 新建相册卡片

```swift
private struct NewAlbumCardView: View {
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack {
                Image(systemName: "plus")
                    .font(.system(size: 40, weight: .light))
                    .foregroundColor(.gray)
                
                Text("新建相册")
                    .font(.system(size: 15))
                    .foregroundColor(.gray)
            }
            .frame(width: 179, height: 179)
            .background(Color(UIColor.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 5))
        }
    }
}
```

### 2.4 数据加载与订阅

```swift
func reloadData() {
    var newAlbums = PhotoDataManager.shared.systemDictionary.map { $0.value }
    
    // 如果有相册权限，添加"新建相册"入口
    if PHPhotoLibrary.hasAccess {
        newAlbums.append(Album(photos: nil, name: "kCreateAlbum", type: .local))
    }
    
    albums = newAlbums
}

func subscribeToAlbumChanges() {
    NotificationCenter.default.publisher(for: .albumChanged)
        .merge(with: NotificationCenter.default.publisher(for: .localAlbumsLoaded))
        .receive(on: DispatchQueue.main)
        .sink { _ in
            reloadData()
        }
        .store(in: &cancellables)
}
```

### 2.5 新建相册 Alert

```swift
func presentNewAlbumAlert() {
    let alert = AlbumHelper.showNewLocalAlert { nameStr in
        if nameStr != nil {
            NoticeHelper.showSuccess("创建成功")
        } else {
            NoticeHelper.showError("创建失败")
        }
    }
    // 显示 alert...
}
```

---

## 3. EasySwiftUI 实现方案

### 3.1 文件结构
```
Features/My/
├── Views/
│   ├── MySystemView.swift
│   └── NewAlbumCardView.swift
└── ViewModels/
    └── MySystemViewModel.swift
```

### 3.2 ViewModel

```swift
// Features/My/ViewModels/MySystemViewModel.swift
import Photos
import Observation

@Observable
final class MySystemViewModel {
    private(set) var albums: [SystemAlbum] = []
    private(set) var canCreateAlbum = false
    
    func loadAlbums() async {
        // 检查权限
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        canCreateAlbum = status == .authorized || status == .limited
        
        // 加载用户相册
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "localizedTitle", ascending: true)]
        
        let collections = PHAssetCollection.fetchAssetCollections(
            with: .album,
            subtype: .any,
            options: options
        )
        
        var loadedAlbums: [SystemAlbum] = []
        collections.enumerateObjects { collection, _, _ in
            let assets = PHAsset.fetchAssets(in: collection, options: nil)
            loadedAlbums.append(SystemAlbum(
                identifier: collection.localIdentifier,
                name: collection.localizedTitle ?? "未命名",
                count: assets.count,
                coverAsset: assets.firstObject
            ))
        }
        
        await MainActor.run {
            albums = loadedAlbums
        }
    }
    
    func createAlbum(name: String) async -> Bool {
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetCollectionChangeRequest.creationRequestForAssetCollection(withTitle: name)
            }
            await loadAlbums()
            return true
        } catch {
            print("Create album failed: \(error)")
            return false
        }
    }
}

struct SystemAlbum: Identifiable {
    let id = UUID()
    let identifier: String
    let name: String
    let count: Int
    let coverAsset: PHAsset?
}
```

### 3.3 View

```swift
// Features/My/Views/MySystemView.swift
import SwiftUI
import Photos

struct MySystemView: View {
    @State private var viewModel = MySystemViewModel()
    @State private var showNewAlbumAlert = false
    @State private var newAlbumName = ""
    
    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]
    
    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 12) {
                // 新建相册入口
                if viewModel.canCreateAlbum {
                    NewAlbumCardView {
                        showNewAlbumAlert = true
                    }
                }
                
                // 相册列表
                ForEach(viewModel.albums) { album in
                    NavigationLink {
                        AlbumPhotoListView(
                            title: album.name,
                            collectionIdentifier: album.identifier
                        )
                    } label: {
                        AlbumCardView(
                            title: album.name,
                            count: album.count,
                            coverAsset: album.coverAsset
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
        }
        .navigationTitle("我的相册")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    SettingView()
                } label: {
                    Image(systemName: "gearshape")
                }
            }
        }
        .task {
            await viewModel.loadAlbums()
        }
        .alert("新建相册", isPresented: $showNewAlbumAlert) {
            TextField("相册名称", text: $newAlbumName)
            Button("取消", role: .cancel) {
                newAlbumName = ""
            }
            Button("创建") {
                Task {
                    let success = await viewModel.createAlbum(name: newAlbumName)
                    newAlbumName = ""
                    // TODO: 显示成功/失败提示
                }
            }
        } message: {
            Text("输入新相册的名称")
        }
    }
}
```

### 3.4 NewAlbumCardView

```swift
// Features/My/Views/NewAlbumCardView.swift
import SwiftUI

struct NewAlbumCardView: View {
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 12) {
                Image(systemName: "plus")
                    .font(.system(size: 36, weight: .light))
                    .foregroundStyle(.secondary)
                
                Text("新建相册")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .aspectRatio(1, contentMode: .fit)
            .background(.quaternary)
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }
}
```

---

## 4. iOS 26 Liquid Glass 适配

```swift
// 使用 Liquid Glass 风格的新建按钮
struct NewAlbumCardView: View {
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 12) {
                Image(systemName: "plus")
                    .font(.system(size: 36, weight: .light))
                
                Text("新建相册")
                    .font(.subheadline)
            }
            .frame(maxWidth: .infinity)
            .aspectRatio(1, contentMode: .fit)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 12))
    }
}
```

---

## 5. 测试要点

- [ ] 相册列表正确加载
- [ ] 新建相册功能正常
- [ ] 空状态显示正确
- [ ] 设置按钮导航正常
- [ ] 相册封面图正确显示

---

## 6. 参考文件

- `temp_easy_ref/MySystemView.swift`
- `temp_easy_ref/AlbumHelper.swift`
