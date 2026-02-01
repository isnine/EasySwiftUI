# 照片详情界面实现指南

## 概述

本文档详细介绍 EasySwiftUI 项目中照片详情界面 (PhotoDetailView) 的完整实现。该界面采用 iOS 26 Liquid Glass 设计语言，提供全屏照片查看、手势缩放、左右滑动切换、缩略图导航等功能。

---

## 架构设计

### MVVM 架构

```
┌─────────────────────────────────────────────────────────────┐
│                      PhotoDetailView                        │
│  ┌───────────────┐ ┌─────────────────┐ ┌────────────────┐   │
│  │PhotoDetailNavBar│ │ZoomableImageView│ │ThumbnailScrubber│ │
│  └───────────────┘ └─────────────────┘ └────────────────┘   │
│  ┌─────────────────────────────────────────────────────┐    │
│  │                    PhotoToolbar                     │    │
│  └─────────────────────────────────────────────────────┘    │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────┐
│                   PhotoDetailViewModel                      │
│  - currentIndex: Int                                        │
│  - photos: [PhotoDetail]                                    │
│  - showControls: Bool                                       │
│  - loadThumbnail(for:size:) async -> UIImage?               │
│  - toggleFavorite() async                                   │
│  - deletePhoto() async -> Bool                              │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────┐
│                       PhotoDetail                           │
│  (Model: wraps PHAsset with convenience properties)         │
└─────────────────────────────────────────────────────────────┘
```

---

## 源码文件结构

```
Features/PhotoDetail/
├── Models/
│   └── PhotoDetail.swift              # 照片数据模型
├── ViewModels/
│   └── PhotoDetailViewModel.swift     # 状态管理和业务逻辑
└── Views/
    ├── PhotoDetailView.swift          # 主视图容器
    ├── ZoomableImageView.swift        # 可缩放图片组件
    ├── PhotoDetailNavBar.swift        # 顶部导航栏
    ├── ThumbnailScrubber.swift        # 底部缩略图轨道
    └── PhotoToolbar.swift             # 底部工具栏
```

---

## 核心组件实现

### 1. 数据模型 - PhotoDetail

**文件**: `Features/PhotoDetail/Models/PhotoDetail.swift`

```swift
import CoreLocation
import Photos

/// Represents detailed information about a photo
struct PhotoDetail: Identifiable, Hashable {
    let id: String
    let asset: PHAsset
    
    var creationDate: Date? {
        asset.creationDate
    }
    
    var location: CLLocation? {
        asset.location
    }
    
    var isFavorite: Bool {
        asset.isFavorite
    }
    
    var mediaType: PHAssetMediaType {
        asset.mediaType
    }
    
    var pixelWidth: Int {
        asset.pixelWidth
    }
    
    var pixelHeight: Int {
        asset.pixelHeight
    }
    
    /// Check if the photo contains detected faces/people
    var containsPeople: Bool {
        // This would require face detection or People album check
        false
    }
    
    init(asset: PHAsset) {
        self.id = asset.localIdentifier
        self.asset = asset
    }
    
    init(from photoItem: PhotoItem) {
        self.id = photoItem.id
        self.asset = photoItem.asset
    }
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
    
    static func == (lhs: PhotoDetail, rhs: PhotoDetail) -> Bool {
        lhs.id == rhs.id
    }
}
```

**设计要点**:
- 使用 `PHAsset` 作为底层数据源，通过计算属性暴露常用字段
- 实现 `Identifiable` 和 `Hashable` 协议，支持 SwiftUI 列表和集合操作
- 提供从 `PhotoItem` 转换的便捷初始化器

---

### 2. ViewModel - PhotoDetailViewModel

**文件**: `Features/PhotoDetail/ViewModels/PhotoDetailViewModel.swift`

```swift
import Photos
import SwiftUI
import UIKit

/// ViewModel for managing photo detail state and actions
@Observable
final class PhotoDetailViewModel {
    private(set) var currentIndex: Int
    private(set) var photos: [PhotoDetail]
    private(set) var currentDisplayedImage: UIImage?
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
    
    // MARK: - Image Loading
    
    func loadThumbnail(for photo: PhotoDetail, size: CGSize) async -> UIImage? {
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
            await refreshCurrentPhoto()
        } catch {
            print("Failed to toggle favorite: \(error)")
        }
    }
    
    /// Deletes the current photo using system confirmation dialog.
    /// - Returns: `true` if view should dismiss (no photos left)
    func deletePhoto() async -> Bool {
        guard let photo = currentPhoto else { return false }
        
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.deleteAssets([photo.asset] as NSArray)
            }
            
            let deletedIndex = currentIndex
            photos.remove(at: deletedIndex)
            
            if photos.isEmpty { return true }
            
            if deletedIndex >= photos.count {
                currentIndex = photos.count - 1
            }
            
            return false
        } catch {
            print("Failed to delete photo: \(error)")
            return false
        }
    }
    
    func toggleControls() {
        withAnimation(.easeInOut(duration: 0.2)) {
            showControls.toggle()
        }
    }
    
    func setCurrentDisplayedImage(_ image: UIImage?) {
        currentDisplayedImage = image
    }
    
    func getImageForSharing() async -> UIImage? {
        if let cached = currentDisplayedImage { return cached }
        guard let photo = currentPhoto else { return nil }
        
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.isNetworkAccessAllowed = true
        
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
    
    private func refreshCurrentPhoto() async {
        guard currentIndex < photos.count else { return }
        
        let result = PHAsset.fetchAssets(
            withLocalIdentifiers: [photos[currentIndex].id],
            options: nil
        )
        
        if let asset = result.firstObject {
            photos[currentIndex] = PhotoDetail(asset: asset)
        }
    }
}
```

**设计要点**:
- 使用 `@Observable` 宏 (iOS 17+) 替代 `ObservableObject`
- 使用 `PHCachingImageManager` 优化图片加载性能
- 使用 `withCheckedContinuation` 将回调式 API 转换为 async/await
- 注意 `hasResumed` 标志防止 continuation 多次 resume

---

### 3. 主视图 - PhotoDetailView

**文件**: `Features/PhotoDetail/Views/PhotoDetailView.swift`

```swift
import Photos
import SwiftUI

#if canImport(UIKit)
import UIKit
#endif

/// Full-screen photo detail view with Liquid Glass UI
struct PhotoDetailView: View {
    @Environment(\.dismiss) private var dismiss
    
    @State private var viewModel: PhotoDetailViewModel
    @State private var showInfoSheet = false
    @State private var shareItem: ShareItem?
    
    init(photoItems: [PhotoItem], initialIndex: Int) {
        _viewModel = State(initialValue: PhotoDetailViewModel(
            photoItems: photoItems,
            initialIndex: initialIndex
        ))
    }
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Background
                Color.black.ignoresSafeArea()
                
                // Main content
                VStack(spacing: 0) {
                    // Navigation bar
                    if viewModel.showControls {
                        PhotoDetailNavBar(
                            formattedDate: viewModel.formattedDate,
                            formattedTime: viewModel.formattedTime,
                            containsPeople: viewModel.currentPhoto?.containsPeople ?? false,
                            onBack: { dismiss() }
                        )
                        .padding(.top, 8)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                    
                    Spacer()
                    
                    // Photo viewer with paging
                    TabView(selection: Binding(
                        get: { viewModel.currentIndex },
                        set: { viewModel.goToPhoto(at: $0) }
                    )) {
                        ForEach(Array(viewModel.photos.enumerated()), id: \.element.id) { index, photo in
                            PhotoPageView(
                                photo: photo,
                                viewModel: viewModel,
                                isCurrentPage: index == viewModel.currentIndex,
                                onTap: { viewModel.toggleControls() }
                            )
                            .tag(index)
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    
                    Spacer()
                    
                    // Bottom controls
                    if viewModel.showControls {
                        VStack(spacing: 16) {
                            ThumbnailScrubber(
                                photos: viewModel.photos,
                                selectedIndex: Binding(
                                    get: { viewModel.currentIndex },
                                    set: { viewModel.goToPhoto(at: $0) }
                                ),
                                onLoadThumbnail: { photo, size in
                                    await viewModel.loadThumbnail(for: photo, size: size)
                                }
                            )
                            
                            PhotoToolbar(
                                isFavorite: viewModel.currentPhoto?.isFavorite ?? false,
                                onShare: {
                                    Task {
                                        if let image = await viewModel.getImageForSharing() {
                                            shareItem = ShareItem(image: image)
                                        }
                                    }
                                },
                                onFavorite: { Task { await viewModel.toggleFavorite() } },
                                onInfo: { showInfoSheet = true },
                                onDelete: {
                                    Task {
                                        let shouldDismiss = await viewModel.deletePhoto()
                                        if shouldDismiss { dismiss() }
                                    }
                                }
                            )
                        }
                        .padding(.bottom, 20)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }
                }
            }
            .animation(.easeInOut(duration: 0.2), value: viewModel.showControls)
        }
        .navigationBarHidden(true)
        .statusBarHidden(!viewModel.showControls)
        .sheet(isPresented: $showInfoSheet) {
            PhotoInfoSheet(photo: viewModel.currentPhoto)
                .presentationDetents([.medium, .large])
        }
        .sheet(item: $shareItem) { item in
            ShareSheet(items: [item.image])
        }
    }
}

/// Individual photo page in the paging view
private struct PhotoPageView: View {
    let photo: PhotoDetail
    let viewModel: PhotoDetailViewModel
    let isCurrentPage: Bool
    var onTap: () -> Void
    
    @State private var image: UIImage?
    @State private var isLoading = true
    
    var body: some View {
        ZStack {
            if let image {
                ZoomableImageView(image: image, onTap: onTap)
            } else {
                ProgressView()
                    .tint(.white)
            }
        }
        .task {
            isLoading = true
            let size = CGSize(
                width: CGFloat(photo.pixelWidth),
                height: CGFloat(photo.pixelHeight)
            )
            image = await viewModel.loadThumbnail(for: photo, size: size)
            isLoading = false
            
            if isCurrentPage {
                viewModel.setCurrentDisplayedImage(image)
            }
        }
        .onChange(of: isCurrentPage) { _, isCurrent in
            if isCurrent {
                viewModel.setCurrentDisplayedImage(image)
            }
        }
    }
}

/// Sheet showing photo metadata
private struct PhotoInfoSheet: View {
    let photo: PhotoDetail?
    
    var body: some View {
        NavigationStack {
            List {
                if let photo {
                    Section("Details") {
                        LabeledContent("Date") {
                            if let date = photo.creationDate {
                                Text(date, style: .date)
                            }
                        }
                        LabeledContent("Time") {
                            if let date = photo.creationDate {
                                Text(date, style: .time)
                            }
                        }
                        LabeledContent("Dimensions") {
                            Text("\(photo.pixelWidth) x \(photo.pixelHeight)")
                        }
                    }
                    
                    if let location = photo.location {
                        Section("Location") {
                            LabeledContent("Latitude") {
                                Text(String(format: "%.6f", location.coordinate.latitude))
                            }
                            LabeledContent("Longitude") {
                                Text(String(format: "%.6f", location.coordinate.longitude))
                            }
                        }
                    }
                }
            }
            .navigationTitle("Photo Info")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

/// Wrapper to make UIImage identifiable for sheet(item:) presentation
private struct ShareItem: Identifiable {
    let id = UUID()
    let image: UIImage
}

/// A SwiftUI wrapper for UIActivityViewController
private struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
```

**设计要点**:
- 使用 `TabView` + `.tabViewStyle(.page)` 实现左右滑动分页
- 控件显示/隐藏使用 `transition` + `animation` 实现平滑动画
- 分享功能使用 `UIActivityViewController` 包装

---

### 4. 可缩放图片 - ZoomableImageView

**文件**: `Features/PhotoDetail/Views/ZoomableImageView.swift`

```swift
import SwiftUI

#if canImport(UIKit)
import UIKit
#endif

/// A view that displays an image with zoom and pan gestures
/// Only enables drag gesture when zoomed in, allowing TabView swipe when at 1x scale
struct ZoomableImageView: View {
    let image: UIImage
    var onTap: (() -> Void)?
    
    @State private var scale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero
    
    private let minScale: CGFloat = 1.0
    private let maxScale: CGFloat = 5.0
    
    /// Whether the image is zoomed in (scale > 1)
    private var isZoomed: Bool {
        scale > 1.01 // Small threshold to avoid floating point issues
    }
    
    var body: some View {
        GeometryReader { geometry in
            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .scaleEffect(scale)
                .offset(offset)
                .frame(width: geometry.size.width, height: geometry.size.height)
                .contentShape(Rectangle())
                .onTapGesture(count: 2) {
                    handleDoubleTap()
                }
                .onTapGesture(count: 1) {
                    onTap?()
                }
                .gesture(magnifyGesture)
                .gesture(isZoomed ? dragGesture(in: geometry) : nil)
                .animation(.interactiveSpring(), value: scale)
                .animation(.interactiveSpring(), value: offset)
        }
    }
    
    // MARK: - Gesture Handlers
    
    private func handleDoubleTap() {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            if scale > 1.0 {
                // Reset to original size
                scale = 1.0
                offset = .zero
            } else {
                // Zoom to 2x
                scale = 2.0
            }
            lastScale = scale
            lastOffset = offset
        }
    }
    
    private var magnifyGesture: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                let newScale = lastScale * value.magnification
                scale = min(max(newScale, minScale), maxScale)
            }
            .onEnded { _ in
                lastScale = scale
                if scale <= minScale {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        scale = 1.0
                        offset = .zero
                        lastOffset = .zero
                        lastScale = 1.0
                    }
                }
            }
    }
    
    private func dragGesture(in geometry: GeometryProxy) -> some Gesture {
        DragGesture(minimumDistance: 5)
            .onChanged { value in
                let newOffset = CGSize(
                    width: lastOffset.width + value.translation.width,
                    height: lastOffset.height + value.translation.height
                )
                
                // Calculate bounds
                let maxOffsetX = (geometry.size.width * (scale - 1)) / 2
                let maxOffsetY = (geometry.size.height * (scale - 1)) / 2
                
                offset = CGSize(
                    width: min(max(newOffset.width, -maxOffsetX), maxOffsetX),
                    height: min(max(newOffset.height, -maxOffsetY), maxOffsetY)
                )
            }
            .onEnded { _ in
                lastOffset = offset
            }
    }
}
```

**设计要点**:
- **关键技术**: 只在放大时 (`isZoomed`) 启用拖动手势，避免与 TabView 滑动冲突
- 使用 `MagnifyGesture` 实现双指缩放
- 双击手势在 1x 和 2x 之间切换
- 拖动边界计算确保图片不会移出可视区域
- 使用 `.interactiveSpring()` 提供流畅的动画反馈

---

### 5. 导航栏 - PhotoDetailNavBar

**文件**: `Features/PhotoDetail/Views/PhotoDetailNavBar.swift`

```swift
import SwiftUI

/// Navigation bar for photo detail view with Liquid Glass style
struct PhotoDetailNavBar: View {
    let formattedDate: String
    let formattedTime: String
    let containsPeople: Bool
    var onBack: () -> Void
    
    var body: some View {
        HStack {
            // Back button
            Button(action: onBack) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.primary)
            }
            .buttonStyle(.plain)
            .frame(width: 44, height: 44)
            .glassEffect(.regular.interactive(), in: .circle)
            
            Spacer()
            
            // Date and time label
            VStack(spacing: 2) {
                Text(formattedDate)
                    .font(.subheadline)
                    .fontWeight(.medium)
                HStack(spacing: 4) {
                    Text(formattedTime)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if containsPeople {
                        Image(systemName: "person.2.fill")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .glassEffect(.regular, in: .capsule)
            
            Spacer()
            
            // Spacer to balance the back button
            Color.clear
                .frame(width: 44, height: 44)
        }
        .padding(.horizontal, 16)
    }
}
```

**Liquid Glass API 使用**:
```swift
// 静态玻璃效果 (非交互元素)
.glassEffect(.regular, in: .capsule)

// 可交互玻璃效果 (按钮)
.glassEffect(.regular.interactive(), in: .circle)
```

---

### 6. 缩略图轨道 - ThumbnailScrubber

**文件**: `Features/PhotoDetail/Views/ThumbnailScrubber.swift`

```swift
import Photos
import SwiftUI

#if canImport(UIKit)
import UIKit
#endif

/// Horizontal scrolling thumbnail strip for quick photo navigation
struct ThumbnailScrubber: View {
    let photos: [PhotoDetail]
    @Binding var selectedIndex: Int
    var onLoadThumbnail: (PhotoDetail, CGSize) async -> UIImage?
    
    private let thumbnailSize: CGFloat = 52
    private let spacing: CGFloat = 4
    
    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: spacing) {
                    ForEach(Array(photos.enumerated()), id: \.element.id) { index, photo in
                        ThumbnailItem(
                            photo: photo,
                            size: thumbnailSize,
                            isSelected: index == selectedIndex,
                            onLoadThumbnail: onLoadThumbnail
                        )
                        .id(index)
                        .onTapGesture {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                selectedIndex = index
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
            }
            .frame(height: thumbnailSize)
            .onChange(of: selectedIndex) { _, newValue in
                withAnimation(.easeInOut(duration: 0.2)) {
                    proxy.scrollTo(newValue, anchor: .center)
                }
            }
        }
    }
}

/// Individual thumbnail item in the scrubber
private struct ThumbnailItem: View {
    let photo: PhotoDetail
    let size: CGFloat
    let isSelected: Bool
    var onLoadThumbnail: (PhotoDetail, CGSize) async -> UIImage?
    
    @State private var thumbnailImage: UIImage?
    
    var body: some View {
        Group {
            if let image = thumbnailImage {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                Rectangle()
                    .fill(Color.gray.opacity(0.3))
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .overlay {
            if isSelected {
                RoundedRectangle(cornerRadius: 4)
                    .stroke(Color.white, lineWidth: 2)
            }
        }
        .opacity(isSelected ? 1.0 : 0.6)
        .scaleEffect(isSelected ? 1.0 : 0.9)
        .task {
            let targetSize = CGSize(width: size * 2, height: size * 2)
            thumbnailImage = await onLoadThumbnail(photo, targetSize)
        }
    }
}
```

**设计要点**:
- 使用 `ScrollViewReader` + `scrollTo` 实现选中项自动居中
- `LazyHStack` 确保大量缩略图的性能
- 选中状态通过透明度、缩放和边框同时展示

---

### 7. 工具栏 - PhotoToolbar

**文件**: `Features/PhotoDetail/Views/PhotoToolbar.swift`

```swift
import SwiftUI

/// Bottom toolbar for photo detail actions with Liquid Glass style
struct PhotoToolbar: View {
    let isFavorite: Bool
    var onShare: () -> Void
    var onFavorite: () -> Void
    var onInfo: () -> Void
    var onDelete: () -> Void
    
    var body: some View {
        HStack(spacing: 0) {
            // Share button (standalone)
            Button(action: onShare) {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 20))
                    .foregroundStyle(.primary)
            }
            .buttonStyle(.plain)
            .frame(width: 56, height: 56)
            .glassEffect(.regular.interactive(), in: .circle)
            
            Spacer()
            
            // Center button group
            HStack(spacing: 0) {
                ToolbarButton(
                    icon: isFavorite ? "heart.fill" : "heart",
                    action: onFavorite
                )
                .foregroundStyle(isFavorite ? .red : .primary)
                
                ToolbarButton(icon: "info.circle", action: onInfo)
            }
            .glassEffect(.regular.interactive(), in: .capsule)
            
            Spacer()
            
            // Delete button (standalone)
            Button(action: onDelete) {
                Image(systemName: "trash")
                    .font(.system(size: 20))
                    .foregroundStyle(.primary)
            }
            .buttonStyle(.plain)
            .frame(width: 56, height: 56)
            .glassEffect(.regular.interactive(), in: .circle)
        }
        .padding(.horizontal, 20)
    }
}

private struct ToolbarButton: View {
    let icon: String
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 20))
        }
        .buttonStyle(.plain)
        .frame(width: 56, height: 56)
    }
}
```

---

## UIKit 项目复用指南

### 方案一: UIHostingController 包装 (推荐)

最简单的方式是使用 `UIHostingController` 将 SwiftUI 视图嵌入 UIKit 项目：

```swift
import SwiftUI
import UIKit
import Photos

class PhotoDetailHostingController: UIHostingController<PhotoDetailView> {
    
    init(photoItems: [PhotoItem], initialIndex: Int) {
        let detailView = PhotoDetailView(
            photoItems: photoItems,
            initialIndex: initialIndex
        )
        super.init(rootView: detailView)
        
        // 隐藏 UIKit 导航栏，使用 SwiftUI 自定义导航栏
        self.navigationController?.setNavigationBarHidden(true, animated: false)
        self.modalPresentationStyle = .fullScreen
    }
    
    @MainActor required dynamic init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
    }
}

// 使用示例
class YourViewController: UIViewController {
    
    func showPhotoDetail(for assets: [PHAsset], startIndex: Int) {
        // 将 PHAsset 转换为 PhotoItem
        let photoItems = assets.map { PhotoItem(asset: $0) }
        
        let hostingController = PhotoDetailHostingController(
            photoItems: photoItems,
            initialIndex: startIndex
        )
        
        // 模态呈现
        present(hostingController, animated: true)
        
        // 或者推入导航栈
        // navigationController?.pushViewController(hostingController, animated: true)
    }
}
```

### 方案二: 适配器模式 (深度集成)

如果需要更深度的 UIKit 集成，可以创建适配器：

```swift
import Photos
import UIKit

/// UIKit 适配器，将 PHAsset 数组转换为可用于 SwiftUI 的数据
struct PhotoDetailAdapter {
    
    /// 从 PHAsset 数组创建 PhotoItem 数组
    static func createPhotoItems(from assets: [PHAsset]) -> [PhotoItem] {
        assets.map { PhotoItem(asset: $0) }
    }
    
    /// 从 PHFetchResult 创建 PhotoItem 数组
    static func createPhotoItems(from fetchResult: PHFetchResult<PHAsset>) -> [PhotoItem] {
        var items: [PhotoItem] = []
        fetchResult.enumerateObjects { asset, _, _ in
            items.append(PhotoItem(asset: asset))
        }
        return items
    }
}

// 在 UIKit 中使用
class PhotoGridViewController: UICollectionViewController {
    
    private var fetchResult: PHFetchResult<PHAsset>!
    
    func collectionView(
        _ collectionView: UICollectionView,
        didSelectItemAt indexPath: IndexPath
    ) {
        let photoItems = PhotoDetailAdapter.createPhotoItems(from: fetchResult)
        let hostingVC = PhotoDetailHostingController(
            photoItems: photoItems,
            initialIndex: indexPath.item
        )
        present(hostingVC, animated: true)
    }
}
```

### 方案三: 纯 UIKit 重写 (完全控制)

如果项目不支持 SwiftUI 或需要完全控制，可以参考以下架构重写：

```swift
import UIKit
import Photos

// MARK: - 可缩放图片视图 (UIKit 版本)

class ZoomableImageViewController: UIViewController, UIScrollViewDelegate {
    
    private let scrollView = UIScrollView()
    private let imageView = UIImageView()
    
    var image: UIImage? {
        didSet {
            imageView.image = image
            updateZoomScale()
        }
    }
    
    var onTap: (() -> Void)?
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupScrollView()
        setupGestures()
    }
    
    private func setupScrollView() {
        scrollView.delegate = self
        scrollView.minimumZoomScale = 1.0
        scrollView.maximumZoomScale = 5.0
        scrollView.showsVerticalScrollIndicator = false
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        
        imageView.contentMode = .scaleAspectFit
        imageView.translatesAutoresizingMaskIntoConstraints = false
        
        view.addSubview(scrollView)
        scrollView.addSubview(imageView)
        
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            
            imageView.widthAnchor.constraint(equalTo: scrollView.widthAnchor),
            imageView.heightAnchor.constraint(equalTo: scrollView.heightAnchor),
            imageView.centerXAnchor.constraint(equalTo: scrollView.centerXAnchor),
            imageView.centerYAnchor.constraint(equalTo: scrollView.centerYAnchor),
        ])
    }
    
    private func setupGestures() {
        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap))
        doubleTap.numberOfTapsRequired = 2
        scrollView.addGestureRecognizer(doubleTap)
        
        let singleTap = UITapGestureRecognizer(target: self, action: #selector(handleSingleTap))
        singleTap.numberOfTapsRequired = 1
        singleTap.require(toFail: doubleTap)
        scrollView.addGestureRecognizer(singleTap)
    }
    
    @objc private func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
        if scrollView.zoomScale > scrollView.minimumZoomScale {
            scrollView.setZoomScale(scrollView.minimumZoomScale, animated: true)
        } else {
            let point = gesture.location(in: imageView)
            let rect = zoomRect(for: 2.0, center: point)
            scrollView.zoom(to: rect, animated: true)
        }
    }
    
    @objc private func handleSingleTap(_ gesture: UITapGestureRecognizer) {
        onTap?()
    }
    
    private func zoomRect(for scale: CGFloat, center: CGPoint) -> CGRect {
        let size = CGSize(
            width: scrollView.bounds.width / scale,
            height: scrollView.bounds.height / scale
        )
        let origin = CGPoint(
            x: center.x - size.width / 2,
            y: center.y - size.height / 2
        )
        return CGRect(origin: origin, size: size)
    }
    
    private func updateZoomScale() {
        guard let image = image else { return }
        
        let widthScale = view.bounds.width / image.size.width
        let heightScale = view.bounds.height / image.size.height
        let minScale = min(widthScale, heightScale)
        
        scrollView.minimumZoomScale = minScale
        scrollView.zoomScale = minScale
    }
    
    // MARK: - UIScrollViewDelegate
    
    func viewForZooming(in scrollView: UIScrollView) -> UIView? {
        imageView
    }
}

// MARK: - 分页容器 (UIKit 版本)

class PhotoPageViewController: UIPageViewController {
    
    private var photos: [PHAsset] = []
    private var currentIndex: Int = 0
    private let imageManager = PHCachingImageManager()
    
    var onPageChanged: ((Int) -> Void)?
    var onTap: (() -> Void)?
    
    init(photos: [PHAsset], initialIndex: Int) {
        self.photos = photos
        self.currentIndex = initialIndex
        super.init(
            transitionStyle: .scroll,
            navigationOrientation: .horizontal,
            options: [.interPageSpacing: 20]
        )
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        dataSource = self
        delegate = self
        
        if let initialVC = viewController(for: currentIndex) {
            setViewControllers([initialVC], direction: .forward, animated: false)
        }
    }
    
    private func viewController(for index: Int) -> ZoomableImageViewController? {
        guard index >= 0 && index < photos.count else { return nil }
        
        let vc = ZoomableImageViewController()
        vc.view.tag = index
        vc.onTap = { [weak self] in
            self?.onTap?()
        }
        
        // 加载图片
        loadImage(for: photos[index]) { image in
            vc.image = image
        }
        
        return vc
    }
    
    private func loadImage(for asset: PHAsset, completion: @escaping (UIImage?) -> Void) {
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.isNetworkAccessAllowed = true
        
        let targetSize = CGSize(
            width: CGFloat(asset.pixelWidth),
            height: CGFloat(asset.pixelHeight)
        )
        
        imageManager.requestImage(
            for: asset,
            targetSize: targetSize,
            contentMode: .aspectFit,
            options: options
        ) { image, info in
            let isDegraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
            if !isDegraded {
                DispatchQueue.main.async {
                    completion(image)
                }
            }
        }
    }
}

extension PhotoPageViewController: UIPageViewControllerDataSource {
    
    func pageViewController(
        _ pageViewController: UIPageViewController,
        viewControllerBefore viewController: UIViewController
    ) -> UIViewController? {
        let index = viewController.view.tag
        return self.viewController(for: index - 1)
    }
    
    func pageViewController(
        _ pageViewController: UIPageViewController,
        viewControllerAfter viewController: UIViewController
    ) -> UIViewController? {
        let index = viewController.view.tag
        return self.viewController(for: index + 1)
    }
}

extension PhotoPageViewController: UIPageViewControllerDelegate {
    
    func pageViewController(
        _ pageViewController: UIPageViewController,
        didFinishAnimating finished: Bool,
        previousViewControllers: [UIViewController],
        transitionCompleted completed: Bool
    ) {
        guard completed,
              let currentVC = viewControllers?.first else { return }
        
        currentIndex = currentVC.view.tag
        onPageChanged?(currentIndex)
    }
}
```

---

## 关键技术点总结

### 1. 手势冲突处理

`ZoomableImageView` 中最关键的设计是：**只在放大状态下启用拖动手势**

```swift
.gesture(isZoomed ? dragGesture(in: geometry) : nil)
```

这确保了：
- 1x 缩放时，用户可以左右滑动切换照片 (TabView 手势生效)
- 放大后，拖动手势接管，用于平移图片

### 2. Photos Framework 异步加载

使用 `withCheckedContinuation` 将回调转换为 async/await：

```swift
return await withCheckedContinuation { continuation in
    var hasResumed = false  // 防止多次 resume
    imageManager.requestImage(...) { image, info in
        let isDegraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
        guard !hasResumed, !isDegraded else { return }
        hasResumed = true
        continuation.resume(returning: image)
    }
}
```

### 3. iOS 26 Liquid Glass 效果

```swift
// 可交互按钮
.glassEffect(.regular.interactive(), in: .circle)

// 静态展示元素
.glassEffect(.regular, in: .capsule)
```

### 4. 控件动画

```swift
if viewModel.showControls {
    PhotoDetailNavBar(...)
        .transition(.opacity.combined(with: .move(edge: .top)))
}
// 配合
.animation(.easeInOut(duration: 0.2), value: viewModel.showControls)
```

---

## 依赖关系

| 组件 | 依赖 |
|------|------|
| `PhotoDetailView` | `PhotoDetailViewModel`, `PhotoDetailNavBar`, `ThumbnailScrubber`, `PhotoToolbar`, `ZoomableImageView` |
| `PhotoDetailViewModel` | `PhotoDetail`, `Photos.framework` |
| `ZoomableImageView` | 无外部依赖 (纯 SwiftUI) |
| `ThumbnailScrubber` | `PhotoDetail` |
| `PhotoToolbar` | 无外部依赖 |

---

## 参考链接

- [Apple Photos Framework Documentation](https://developer.apple.com/documentation/photokit)
- [SwiftUI MagnifyGesture](https://developer.apple.com/documentation/swiftui/magnifygesture)
- [iOS 26 Liquid Glass](https://developer.apple.com/documentation/swiftui/glasseffect)
- [Human Interface Guidelines - Photos](https://developer.apple.com/design/human-interface-guidelines/photos)
