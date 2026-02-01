# SearchView 设计文档

本文档描述如何在 EasySwiftUI 中实现搜索功能，参考 easy 项目的实现。

---

## 1. 功能概述

搜索功能允许用户通过关键字搜索所有相册（包括分类相册、标签相册、地点相册等）。

### 功能点
- 搜索栏 UI
- 防抖搜索逻辑
- 搜索结果网格展示
- 空状态提示

---

## 2. Easy 项目实现分析

### 2.1 文件结构
```
easy/Module/Search/SwiftUI/
├── SearchView.swift
└── AlbumSearchCellView.swift
```

### 2.2 SearchView 实现

```swift
struct SearchView: View {
    @State private var searchText = ""
    @State private var albums: [Album] = []
    
    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
    ]
    
    var body: some View {
        VStack(spacing: 0) {
            searchBar      // 搜索栏
            content        // 内容区域
        }
        .onChange(of: searchText) { _, newValue in
            debounceSearch(keyword: newValue)
        }
    }
    
    // 搜索栏
    var searchBar: some View {
        HStack {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.gray)
            
            TextField("搜索相册", text: $searchText)
                .textFieldStyle(.plain)
                .submitLabel(.search)
            
            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.gray)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color(UIColor.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }
    
    // 内容区域
    @ViewBuilder
    var content: some View {
        if searchText.isEmpty {
            emptyHintView(text: "输入关键字搜索相册")
        } else if albums.isEmpty {
            emptyHintView(text: "没有找到相关相册")
        } else {
            albumGrid
        }
    }
    
    // 搜索结果网格
    var albumGrid: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(albums, id: \.key) { album in
                    NavigationLink {
                        AlbumPhotoListView(album: album)
                    } label: {
                        AlbumSearchCellView(album: album)
                    }
                }
            }
            .padding()
        }
        .scrollDismissesKeyboard(.interactively)
    }
}
```

### 2.3 防抖搜索逻辑

```swift
func debounceSearch(keyword: String) {
    Task {
        // 200ms 防抖
        try? await Task.sleep(for: .milliseconds(200))
        
        // 确保关键字未变化
        guard keyword == searchText else { return }
        
        await performSearch(keyword: keyword)
    }
}

@MainActor
func performSearch(keyword: String) {
    guard !keyword.isEmpty else {
        albums = []
        return
    }
    
    // 获取所有相册
    let allAlbums = getAllAlbums()
    
    // 过滤匹配的相册
    albums = allAlbums.filter {
        NSLocalizedString($0.key, comment: "")
            .localizedCaseInsensitiveContains(keyword)
    }.sorted { $0.photos.count > $1.photos.count }
}

func getAllAlbums() -> [Album] {
    var allAlbums: [Album] = []
    allAlbums.append(contentsOf: PhotoDataManager.shared.categoryAlbums.values)
    allAlbums.append(contentsOf: PhotoDataManager.shared.thingAlbums.values)
    allAlbums.append(contentsOf: PhotoDataManager.shared.locationAlbums.values)
    allAlbums.append(contentsOf: PhotoDataManager.shared.typeDictionary.values)
    return allAlbums
}
```

### 2.4 AlbumSearchCellView

```swift
struct AlbumSearchCellView: View {
    let album: Album
    
    @State private var thumbnails: [UIImage?] = [nil, nil, nil]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // 图片网格 (1大 + 2小)
            HStack(spacing: 1) {
                thumbnailImage(thumbnails[0], size: CGSize(width: 119, height: 119))
                
                VStack(spacing: 1) {
                    thumbnailImage(thumbnails[1], size: CGSize(width: 59, height: 59))
                    thumbnailImage(thumbnails[2], size: CGSize(width: 59, height: 59))
                }
            }
            
            // 相册信息
            VStack(alignment: .leading, spacing: 4) {
                Text(album.name)
                    .font(.system(size: 15))
                    .lineLimit(1)
                
                Text("\(album.photos.count)")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }
            .padding()
        }
        .background(Color(UIColor.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 5))
        .task {
            await loadThumbnails()
        }
    }
    
    func loadThumbnails() async {
        let assets = album.photos.prefix(3).map { $0.asset }
        let images = await ThumbnailLoader.shared.loadThumbnails(for: Array(assets))
        thumbnails = images
    }
}
```

---

## 3. EasySwiftUI 实现方案

### 3.1 文件结构
```
Features/Search/
├── Views/
│   ├── SearchView.swift
│   └── SearchResultCell.swift
├── ViewModels/
│   └── SearchViewModel.swift
└── Models/
    └── SearchResult.swift
```

### 3.2 SearchViewModel

```swift
// Features/Search/ViewModels/SearchViewModel.swift
import SwiftData
import Photos

@Observable
final class SearchViewModel {
    var searchText = ""
    private(set) var results: [SearchResult] = []
    private(set) var isSearching = false
    
    private var searchTask: Task<Void, Never>?
    private let modelContext: ModelContext
    
    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }
    
    func search() {
        // 取消之前的搜索
        searchTask?.cancel()
        
        let keyword = searchText.trimmingCharacters(in: .whitespaces)
        guard !keyword.isEmpty else {
            results = []
            return
        }
        
        searchTask = Task {
            // 200ms 防抖
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled else { return }
            
            isSearching = true
            defer { isSearching = false }
            
            await performSearch(keyword: keyword)
        }
    }
    
    @MainActor
    private func performSearch(keyword: String) async {
        var allResults: [SearchResult] = []
        
        // 1. 搜索 Category 相册 (8个分类)
        let categories = RecognitionCategory.allCases.filter {
            $0.displayName.localizedCaseInsensitiveContains(keyword)
        }
        for category in categories {
            let count = await countPhotosForCategory(category)
            if count > 0 {
                allResults.append(SearchResult(
                    type: .category,
                    name: category.displayName,
                    identifier: category.rawValue,
                    photoCount: count
                ))
            }
        }
        
        // 2. 搜索 Things 相册 (Vision 标签)
        let thingsResults = await searchThings(keyword: keyword)
        allResults.append(contentsOf: thingsResults)
        
        // 3. 搜索 Location 相册
        let locationResults = await searchLocations(keyword: keyword)
        allResults.append(contentsOf: locationResults)
        
        // 4. 搜索 Local 相册 (用户相册)
        let localResults = await searchLocalAlbums(keyword: keyword)
        allResults.append(contentsOf: localResults)
        
        // 按照片数量排序
        results = allResults.sorted { $0.photoCount > $1.photoCount }
    }
    
    private func searchThings(keyword: String) async -> [SearchResult] {
        let descriptor = FetchDescriptor<PhotoTag>()
        guard let tags = try? modelContext.fetch(descriptor) else { return [] }
        
        // 收集所有唯一标签
        var tagCounts: [String: Int] = [:]
        for tag in tags {
            for entry in tag.tags {
                if entry.name.localizedCaseInsensitiveContains(keyword) {
                    tagCounts[entry.name, default: 0] += 1
                }
            }
        }
        
        return tagCounts.map { name, count in
            SearchResult(type: .thing, name: name, identifier: name, photoCount: count)
        }
    }
    
    private func searchLocations(keyword: String) async -> [SearchResult] {
        let descriptor = FetchDescriptor<LocationData>(
            predicate: #Predicate { $0.name.localizedStandardContains(keyword) }
        )
        guard let locations = try? modelContext.fetch(descriptor) else { return [] }
        
        return locations.map {
            SearchResult(type: .location, name: $0.name, identifier: $0.name, photoCount: $0.photoIdentifiers.count)
        }
    }
    
    private func searchLocalAlbums(keyword: String) async -> [SearchResult] {
        let options = PHFetchOptions()
        let collections = PHAssetCollection.fetchAssetCollections(with: .album, subtype: .any, options: options)
        
        var results: [SearchResult] = []
        collections.enumerateObjects { collection, _, _ in
            if let title = collection.localizedTitle,
               title.localizedCaseInsensitiveContains(keyword) {
                let count = PHAsset.fetchAssets(in: collection, options: nil).count
                results.append(SearchResult(
                    type: .local,
                    name: title,
                    identifier: collection.localIdentifier,
                    photoCount: count
                ))
            }
        }
        return results
    }
}
```

### 3.3 SearchResult Model

```swift
// Features/Search/Models/SearchResult.swift
struct SearchResult: Identifiable {
    enum ResultType {
        case category
        case thing
        case location
        case local
        case type
    }
    
    let id = UUID()
    let type: ResultType
    let name: String
    let identifier: String
    let photoCount: Int
}
```

### 3.4 SearchView

```swift
// Features/Search/Views/SearchView.swift
import SwiftUI

struct SearchView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var viewModel: SearchViewModel?
    @FocusState private var isSearchFocused: Bool
    
    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]
    
    var body: some View {
        VStack(spacing: 0) {
            searchBar
            content
        }
        .navigationTitle("搜索")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            viewModel = SearchViewModel(modelContext: modelContext)
        }
    }
    
    // MARK: - Search Bar
    
    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            
            TextField("搜索相册", text: Binding(
                get: { viewModel?.searchText ?? "" },
                set: { 
                    viewModel?.searchText = $0
                    viewModel?.search()
                }
            ))
            .textFieldStyle(.plain)
            .submitLabel(.search)
            .focused($isSearchFocused)
            
            if !(viewModel?.searchText.isEmpty ?? true) {
                Button {
                    viewModel?.searchText = ""
                    viewModel?.search()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(.quaternary)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }
    
    // MARK: - Content
    
    @ViewBuilder
    private var content: some View {
        if viewModel?.searchText.isEmpty ?? true {
            ContentUnavailableView(
                "搜索相册",
                systemImage: "magnifyingglass",
                description: Text("输入关键字搜索分类、标签、地点或相册")
            )
        } else if viewModel?.results.isEmpty ?? true {
            ContentUnavailableView.search(text: viewModel?.searchText ?? "")
        } else {
            resultsGrid
        }
    }
    
    private var resultsGrid: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(viewModel?.results ?? []) { result in
                    NavigationLink {
                        destinationView(for: result)
                    } label: {
                        SearchResultCell(result: result)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
        }
        .scrollDismissesKeyboard(.interactively)
    }
    
    @ViewBuilder
    private func destinationView(for result: SearchResult) -> some View {
        switch result.type {
        case .category:
            if let category = RecognitionCategory(rawValue: result.identifier) {
                AlbumPhotoListView(title: result.name, category: category)
            }
        case .thing:
            AlbumPhotoListView(title: result.name, tagName: result.identifier)
        case .location:
            AlbumPhotoListView(title: result.name, locationName: result.identifier)
        case .local:
            AlbumPhotoListView(title: result.name, collectionIdentifier: result.identifier)
        case .type:
            AlbumPhotoListView(title: result.name, smartAlbumSubtype: nil)
        }
    }
}
```

---

## 4. 注意事项

### 4.1 搜索性能
- 使用 200ms 防抖避免频繁搜索
- 取消之前的搜索任务
- 考虑添加搜索缓存

### 4.2 多语言支持
- 使用 `localizedCaseInsensitiveContains` 进行匹配
- 分类名称需要本地化

### 4.3 键盘处理
- 使用 `.scrollDismissesKeyboard(.interactively)` 支持滚动时收起键盘

---

## 5. 参考文件

- `temp_easy_ref/SearchView.swift`
- `temp_easy_ref/AlbumSearchCellView.swift`
