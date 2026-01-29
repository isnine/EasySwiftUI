# 照片详情页面设计分析

## 概述

这是一个 iOS 26 风格的照片详情页面,采用 Liquid Glass 设计语言。页面用于查看单张照片的完整内容,并提供相关的操作功能。

---

## UI 结构分析

### 1. 导航栏 (Navigation Bar)

| 元素 | 描述 | 样式 |
|------|------|------|
| 返回按钮 | 左上角 `<` 图标 | Liquid Glass 圆形按钮 |
| 日期时间标签 | 居中显示 "2025年12月24日 18:34" + 人物图标 | Liquid Glass 胶囊形状 |
| 更多按钮 | 右上角 `•••` 图标 | Liquid Glass 圆形按钮 |

**注意**: 日期标签右侧有一个小人图标,表示照片中识别到了人物。

### 2. 主图片区域 (Main Photo Area)

- 全屏宽度显示
- 照片自适应尺寸,保持比例
- 支持手势操作:
  - 捏合缩放 (Pinch to Zoom)
  - 双击放大 (Double Tap to Zoom)
  - 滑动切换 (Swipe to Navigate)
- 右上角有一个 AI 功能按钮 (可能是 Visual Look Up 或编辑功能)

### 3. 缩略图轨道 (Thumbnail Scrubber)

- 水平滚动的缩略图条
- 当前选中照片高亮显示
- 快速浏览和跳转到其他照片
- 缩略图按时间顺序排列

### 4. 底部工具栏 (Bottom Toolbar)

| 按钮 | SF Symbol | 功能 |
|------|-----------|------|
| 分享 | `square.and.arrow.up` | 分享照片 |
| 收藏 | `heart` | 添加到收藏夹 |
| 信息 | `info.circle` | 查看照片详情 (EXIF等) |
| 调整 | `slider.horizontal.3` | 编辑/调整照片 |
| 删除 | `trash` | 删除照片 |

**样式**: 所有按钮采用 Liquid Glass 效果,分为两组:
- 左侧单独: 分享按钮
- 中间一组: 收藏、信息、调整
- 右侧单独: 删除按钮

---

## 实现计划

### Phase 1: 基础结构

#### 1.1 创建数据模型

```swift
// PhotoDetail.swift
struct PhotoDetail: Identifiable {
    let id: String
    let asset: PHAsset
    let creationDate: Date?
    let location: CLLocation?
    let isFavorite: Bool
    let containsPeople: Bool
}
```

#### 1.2 创建主视图

```swift
// PhotoDetailView.swift
struct PhotoDetailView: View {
    let photo: PhotoDetail
    @State private var currentScale: CGFloat = 1.0
    @State private var isFavorite: Bool
    
    var body: some View {
        // 主体结构
    }
}
```

### Phase 2: 导航栏组件

#### 2.1 返回按钮

```swift
Button(action: dismiss) {
    Image(systemName: "chevron.left")
}
.glassEffect(.regular.interactive(), in: .circle)
```

#### 2.2 日期时间标签

```swift
HStack(spacing: 4) {
    Text(formattedDate)
    if containsPeople {
        Image(systemName: "person.2.fill")
            .font(.caption)
    }
}
.glassEffect(.regular, in: .capsule)
```

#### 2.3 更多按钮

```swift
Menu {
    // 更多操作选项
} label: {
    Image(systemName: "ellipsis")
}
.glassEffect(.regular.interactive(), in: .circle)
```

### Phase 3: 图片查看器

#### 3.1 可缩放图片

- 使用 `MagnifyGesture` 实现缩放
- 使用 `DragGesture` 实现平移
- 双击手势切换缩放级别

```swift
struct ZoomableImageView: View {
    let image: UIImage
    @State private var scale: CGFloat = 1.0
    @State private var offset: CGSize = .zero
    
    var body: some View {
        Image(uiImage: image)
            .resizable()
            .aspectRatio(contentMode: .fit)
            .scaleEffect(scale)
            .offset(offset)
            .gesture(magnifyGesture)
            .gesture(dragGesture)
            .onTapGesture(count: 2) { toggleZoom() }
    }
}
```

#### 3.2 照片切换

- 使用 `TabView` 配合 `.tabViewStyle(.page)` 实现左右滑动
- 或自定义 `PageViewController` 包装 UIKit

### Phase 4: 缩略图轨道

```swift
struct ThumbnailScrubber: View {
    let photos: [PhotoDetail]
    @Binding var selectedIndex: Int
    
    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 4) {
                    ForEach(photos.indices, id: \.self) { index in
                        ThumbnailItem(
                            photo: photos[index],
                            isSelected: index == selectedIndex
                        )
                        .id(index)
                        .onTapGesture {
                            selectedIndex = index
                        }
                    }
                }
            }
            .onChange(of: selectedIndex) { _, newValue in
                withAnimation {
                    proxy.scrollTo(newValue, anchor: .center)
                }
            }
        }
    }
}
```

### Phase 5: 底部工具栏

```swift
struct PhotoToolbar: View {
    let onShare: () -> Void
    let onFavorite: () -> Void
    let onInfo: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    
    @Binding var isFavorite: Bool
    
    var body: some View {
        HStack(spacing: 20) {
            // 分享按钮 (单独)
            Button(action: onShare) {
                Image(systemName: "square.and.arrow.up")
            }
            .glassEffect(.regular.interactive(), in: .circle)
            
            Spacer()
            
            // 中间按钮组
            HStack(spacing: 0) {
                Button(action: onFavorite) {
                    Image(systemName: isFavorite ? "heart.fill" : "heart")
                }
                Button(action: onInfo) {
                    Image(systemName: "info.circle")
                }
                Button(action: onEdit) {
                    Image(systemName: "slider.horizontal.3")
                }
            }
            .glassEffect(.regular.interactive(), in: .capsule)
            
            Spacer()
            
            // 删除按钮 (单独)
            Button(action: onDelete) {
                Image(systemName: "trash")
            }
            .glassEffect(.regular.interactive(), in: .circle)
        }
        .padding(.horizontal)
    }
}
```

---

## 文件结构

```
Features/PhotoDetail/
├── Models/
│   └── PhotoDetail.swift           # 照片详情数据模型
├── Views/
│   ├── PhotoDetailView.swift       # 主视图
│   ├── ZoomableImageView.swift     # 可缩放图片组件
│   ├── ThumbnailScrubber.swift     # 缩略图轨道
│   ├── PhotoDetailNavBar.swift     # 导航栏
│   └── PhotoToolbar.swift          # 底部工具栏
└── Services/
    └── PhotoDetailService.swift    # 照片加载服务
```

---

## 技术要点

### 1. Photos Framework 集成

```swift
// 加载高清图片
func loadFullSizeImage(for asset: PHAsset) async -> UIImage? {
    let options = PHImageRequestOptions()
    options.deliveryMode = .highQualityFormat
    options.isNetworkAccessAllowed = true
    
    return await withCheckedContinuation { continuation in
        PHImageManager.default().requestImage(
            for: asset,
            targetSize: PHImageManagerMaximumSize,
            contentMode: .aspectFit,
            options: options
        ) { image, _ in
            continuation.resume(returning: image)
        }
    }
}
```

### 2. Liquid Glass 效果

```swift
// iOS 26+ Liquid Glass API
.glassEffect(.regular, in: .capsule)           // 静态玻璃效果
.glassEffect(.regular.interactive(), in: .circle)  // 可交互玻璃效果
```

### 3. 手势处理

- `MagnifyGesture` - 缩放
- `DragGesture` - 平移
- `TapGesture` - 单击/双击
- `RotationGesture` - 旋转 (可选)

### 4. 状态管理

使用 `@Observable` 管理视图状态:

```swift
@Observable
final class PhotoDetailViewModel {
    private(set) var currentPhoto: PhotoDetail?
    private(set) var fullSizeImage: UIImage?
    private(set) var isLoading = false
    var isFavorite: Bool = false
    
    func loadPhoto(_ asset: PHAsset) async { ... }
    func toggleFavorite() async { ... }
    func deletePhoto() async { ... }
}
```

---

## 交互细节

| 手势 | 行为 |
|------|------|
| 单击屏幕 | 显示/隐藏 UI 控件 |
| 双击图片 | 放大到 2x / 恢复原始大小 |
| 捏合 | 缩放图片 (1x - 5x) |
| 拖动 | 平移已放大的图片 |
| 左右滑动 | 切换上一张/下一张照片 |
| 下拉 | 关闭详情页 (可选) |

---

## 待办事项

- [x] Phase 1: 创建基础数据模型和视图结构
- [x] Phase 2: 实现导航栏组件 (Liquid Glass 样式)
- [x] Phase 3: 实现可缩放图片查看器
- [x] Phase 4: 实现缩略图轨道
- [x] Phase 5: 实现底部工具栏
- [x] Phase 6: 集成 Photos Framework
- [ ] Phase 7: 添加转场动画
- [ ] Phase 8: 优化性能 (图片缓存、预加载)

---

## 实现状态

**状态**: Phase 1-6 已完成

### 已创建文件

| 文件 | 描述 |
|------|------|
| `Features/PhotoDetail/Models/PhotoDetail.swift` | 照片详情数据模型 |
| `Features/PhotoDetail/ViewModels/PhotoDetailViewModel.swift` | 视图模型,管理状态和操作 |
| `Features/PhotoDetail/Views/PhotoDetailView.swift` | 主视图,全屏照片详情页 |
| `Features/PhotoDetail/Views/ZoomableImageView.swift` | 可缩放图片组件 |
| `Features/PhotoDetail/Views/PhotoDetailNavBar.swift` | Liquid Glass 导航栏 |
| `Features/PhotoDetail/Views/ThumbnailScrubber.swift` | 缩略图轨道 |
| `Features/PhotoDetail/Views/PhotoToolbar.swift` | 底部工具栏 |

### 已实现功能

- 从照片网格点击进入详情页
- Liquid Glass 风格的导航栏和工具栏
- 图片缩放 (捏合、双击)
- 图片平移 (拖动)
- 左右滑动切换照片
- 缩略图轨道快速跳转
- 单击显示/隐藏 UI 控件
- 收藏/取消收藏功能
- 删除照片功能 (带确认对话框)
- 照片信息查看 (日期、尺寸、位置)
