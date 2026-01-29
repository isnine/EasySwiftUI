# 智能相册页面设计方案 (iOS 26 + Liquid Glass)

## 实现进度

| 阶段 | 描述 | 状态 |
|------|------|------|
| Phase 1 | 相册网格布局 (2列, 正方形卡片, 封面图, 标题/数量) | **已完成** |
| Phase 2 | 分类选择器 (类别/事物/地点/类型) | 待开发 |
| Phase 3 | Liquid Glass 效果 | 待开发 |
| Phase 4 | 相册详情页 | 待开发 |
| Phase 5 | 真实智能相册数据 (Photos framework) | 待开发 |

---

## Phase 1 实现详情 (已完成)

### 需求规格

- **布局**: 2 列网格, 可无限滚动
- **卡片形状**: 正方形, 圆角 16pt
- **封面图片**: 显示相册第一张照片 (从真实照片库加载)
- **标题**: 左下角, 显示相册类型 (如 "风景", "人物")
- **副标题**: 第二行, 字体稍小, 显示照片数量 (如 "4,119 张照片")
- **渐变遮罩**: 底部渐变让文字更清晰

### 已创建文件

```
Features/SmartAlbum/
├── Models/
│   └── SmartAlbum.swift        # 相册数据模型 + Mock 数据
└── Views/
    ├── SmartAlbumView.swift    # 主视图 (NavigationStack + ScrollView + LazyVGrid)
    └── SmartAlbumCard.swift    # 相册卡片组件
```

### 核心代码

#### SmartAlbum.swift (数据模型)

```swift
struct SmartAlbum: Identifiable, Hashable {
    let id: UUID
    let title: String
    let photoCount: Int
    let coverImageName: String
}

extension SmartAlbum {
    static let mockAlbums: [SmartAlbum] = [
        SmartAlbum(title: "风景", photoCount: 4119, coverImageName: "photo1"),
        SmartAlbum(title: "人物", photoCount: 2847, coverImageName: "photo2"),
        // ...
    ]
}
```

#### SmartAlbumCard.swift (卡片组件)

```swift
struct SmartAlbumCard: View {
    let album: SmartAlbum
    let coverImage: UIImage?
    
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            // 封面图片
            coverImageView
            
            // 底部渐变遮罩
            LinearGradient(
                colors: [.clear, .black.opacity(0.6)],
                startPoint: .center,
                endPoint: .bottom
            )
            
            // 标题和数量
            VStack(alignment: .leading, spacing: 2) {
                Text(album.title)
                    .font(.headline)
                    .foregroundStyle(.white)
                
                Text("\(album.photoCount) 张照片")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.8))
            }
            .padding(12)
        }
        .aspectRatio(1, contentMode: .fill)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}
```

#### SmartAlbumView.swift (主视图)

```swift
struct SmartAlbumView: View {
    @State private var albums: [SmartAlbum] = SmartAlbum.mockAlbums
    @State private var coverImages: [UUID: UIImage] = [:]
    
    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]
    
    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(albums) { album in
                        SmartAlbumCard(
                            album: album,
                            coverImage: coverImages[album.id]
                        )
                    }
                }
                .padding(.horizontal, 16)
            }
            .navigationTitle("智能")
            .task {
                await loadCoverImages()
            }
        }
    }
}
```

---

## 设计分析

从参考图可以看到智能相册的设计:

- 顶部导航: 标题 "智能" + 分类标签 (类别/事物/地点/类型) + 搜索
- 相册卡片: 2列网格, 每个卡片包含缩略图 + 名称 + 数量
- 底部 Tab: 带有 Liquid Glass 效果的 TabBar

### 布局示意图

```
┌─────────────────────────────────────┐
│            智能           🔍 Search  │  ← 导航标题
├─────────────────────────────────────┤
│ ┌─────────────────────────────────┐ │
│ │ [类别] [事物] [地点] [类型]      │ │  ← Segmented Picker (Glass)
│ └─────────────────────────────────┘ │
├─────────────────────────────────────┤
│                                     │
│  ┌───────────┐   ┌───────────┐     │
│  │           │   │           │     │
│  │   图片    │   │   图片    │     │  ← 相册卡片 (Glass Card)
│  ├───────────┤   ├───────────┤     │
│  │ 风景      │   │ 人物      │     │
│  │ 4,119     │   │ 2,847     │     │
│  └───────────┘   └───────────┘     │
│                                     │
│  ┌───────────┐   ┌───────────┐     │
│  │    ...    │   │    ...    │     │
│  └───────────┘   └───────────┘     │
│                                     │
├─────────────────────────────────────┤
│      [照片]  [智能]  [🔍]           │  ← Tab Bar (Glass)
└─────────────────────────────────────┘
```

---

## Phase 2-5 待实现功能

### Phase 2: 分类选择器

```swift
enum SmartAlbumCategory: String, CaseIterable, Identifiable {
    case category = "类别"
    case objects = "事物"
    case places = "地点"
    case types = "类型"
    
    var id: String { rawValue }
}

private var categoryPicker: some View {
    HStack(spacing: 0) {
        ForEach(SmartAlbumCategory.allCases) { category in
            Button {
                withAnimation(.spring(response: 0.3)) {
                    selectedCategory = category
                }
            } label: {
                Text(category.rawValue)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(selectedCategory == category ? .primary : .secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .glassEffect(
                selectedCategory == category ? .regular.interactive() : .clear,
                in: .capsule
            )
        }
    }
    .padding(4)
    .glassEffect(.regular, in: .capsule)
}
```

### Phase 3: Liquid Glass 效果

| 元素 | Liquid Glass 处理 | 说明 |
|------|------------------|------|
| 分类选择器 | `.glassEffect(.regular, in: .capsule)` | 整体容器用玻璃, 选中项用 `.interactive()` |
| 相册卡片 | `.glassEffect(.regular.interactive(), in: .rect(cornerRadius: 16))` | 可点击, 需要 interactive |
| 底部工具栏 | `.glassEffect(.regular, in: .capsule)` | 保持现有设计 |
| TabBar | 系统自动处理 | iOS 26 TabView 自带 Glass 效果 |

### Phase 4: 相册详情页

```swift
.navigationDestination(for: SmartAlbum.self) { album in
    AlbumDetailView(album: album)
}
```

### Phase 5: 真实智能相册数据

使用 `PHAssetCollection` 获取系统智能相册:

```swift
let smartAlbums = PHAssetCollection.fetchAssetCollections(
    with: .smartAlbum,
    subtype: .any,
    options: nil
)
```

---

## 交互动画建议

```swift
// 卡片点击反馈
.scaleEffect(isPressed ? 0.96 : 1.0)
.animation(.spring(response: 0.2), value: isPressed)

// 分类切换动画
.animation(.spring(response: 0.3, dampingFraction: 0.8), value: selectedCategory)
```

---

## 最终文件结构

```
Features/SmartAlbum/
├── Views/
│   ├── SmartAlbumView.swift       # 主视图
│   ├── SmartAlbumCard.swift       # 相册卡片组件
│   └── CategoryPickerView.swift   # 分类选择器 (Phase 2)
├── Models/
│   ├── SmartAlbum.swift           # 相册模型
│   └── SmartAlbumCategory.swift   # 分类枚举 (Phase 2)
└── ViewModels/
    └── SmartAlbumViewModel.swift  # 数据管理 (Phase 5)
```
