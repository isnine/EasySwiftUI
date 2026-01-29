智能相册页面设计方案 (iOS 26 + Liquid Glass)
设计分析
从你的第二张图可以看到,你的智能相册有:

- 顶部导航: 标题 "简忆" + 分类标签 (类别/事物/地点/类型) + 搜索
- 相册卡片: 2列网格,每个卡片包含缩略图拼贴 + 名称 + 数量
- 底部 Tab: 带有 Liquid Glass 效果的 TabBar
  推荐设计方案
  ┌─────────────────────────────────────┐
  │ 智能 🔍 Search │ ← 导航标题
  ├─────────────────────────────────────┤
  │ ┌─────────────────────────────────┐ │
  │ │ [类别] [事物] [地点] [类型] │ │ ← Segmented Picker (Glass)
  │ └─────────────────────────────────┘ │
  ├─────────────────────────────────────┤
  │ │
  │ ┌───────────┐ ┌───────────┐ │
  │ │ ▪▪▪▪ │ │ ▪▪▪▪ │ │
  │ │ ▪▪▪▪ 图片 │ │ ▪▪▪▪ 图片 │ │ ← 相册卡片 (Glass Card)
  │ ├───────────┤ ├───────────┤ │
  │ │ 其他 │ │ 风景 │ │
  │ │ 27,484 │ │ 4,119 │ │
  │ └───────────┘ └───────────┘ │
  │ │
  │ ┌───────────┐ ┌───────────┐ │
  │ │ │ │ │ │
  │ │ ... │ │ ... │ │
  │ └───────────┘ └───────────┘ │
  │ │
  ├─────────────────────────────────────┤
  │ [照片] [智能] [🔍] │ ← Tab Bar (Glass)
  └─────────────────────────────────────┘
  核心代码实现

1.  数据模型
    // SmartAlbumCategory.swift
    enum SmartAlbumCategory: String, CaseIterable, Identifiable {
    case category = "类别"
    case objects = "事物"
    case places = "地点"
    case types = "类型"
        var id: String { rawValue }
    }
    // SmartAlbum.swift
    struct SmartAlbum: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let count: Int
    let thumbnails: [String] // Asset identifiers
    let systemImage: String? // 备用图标
    }
2.  主视图结构
    // SmartAlbumView.swift
    struct SmartAlbumView: View {
    @State private var selectedCategory: SmartAlbumCategory = .category
    @State private var albums: [SmartAlbum] = []
        private let columns = [
            GridItem(.flexible(), spacing: 16),
            GridItem(.flexible(), spacing: 16)
        ]

        var body: some View {
            NavigationStack {
                ScrollView {
                    VStack(spacing: 20) {
                        // 分类选择器 - Liquid Glass 风格
                        categoryPicker

                        // 相册网格
                        albumGrid
                    }
                    .padding(.horizontal, 16)
                }
                .navigationTitle("智能")
                .background(Color(.systemGroupedBackground))
            }
        }

        // MARK: - Category Picker

        private var categoryPicker: some View {
            GlassEffectContainer(spacing: 0) {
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
            }
            .glassEffect(.regular, in: .capsule)
        }

        // MARK: - Album Grid

        private var albumGrid: some View {
            LazyVGrid(columns: columns, spacing: 16) {
                ForEach(albums) { album in
                    NavigationLink(value: album) {
                        SmartAlbumCard(album: album)
                    }
                    .buttonStyle(.plain)
                }
            }
            .navigationDestination(for: SmartAlbum.self) { album in
                AlbumDetailView(album: album)
            }
        }
    }
3.  相册卡片 (核心组件)
    // SmartAlbumCard.swift
    struct SmartAlbumCard: View {
    let album: SmartAlbum
        var body: some View {
            VStack(alignment: .leading, spacing: 0) {
                // 缩略图区域 - 2x2 或 2x3 布局
                thumbnailGrid
                    .aspectRatio(1.2, contentMode: .fill)
                    .clipShape(RoundedRectangle(cornerRadius: 12))

                // 信息区域
                VStack(alignment: .leading, spacing: 4) {
                    Text(album.name)
                        .font(.headline)
                        .foregroundStyle(.primary)

                    Text("\(album.count)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 12)
                .padding(.horizontal, 12)
            }
            .background(.background)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 16))
        }

        private var thumbnailGrid: some View {
            GeometryReader { geometry in
                let size = geometry.size
                let cols = 3
                let rows = 2
                let itemWidth = size.width / CGFloat(cols)
                let itemHeight = size.height / CGFloat(rows)

                ZStack {
                    // 背景渐变
                    LinearGradient(
                        colors: [.gray.opacity(0.1), .gray.opacity(0.2)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )

                    // 缩略图网格
                    LazyVGrid(
                        columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: cols),
                        spacing: 2
                    ) {
                        ForEach(0..<min(6, album.thumbnails.count), id: \.self) { index in
                            AsyncThumbnailView(assetId: album.thumbnails[index])
                                .frame(width: itemWidth - 2, height: itemHeight - 2)
                        }
                    }
                }
            }
        }
    }
4.  分类选择器变体 (滚动式)
    如果你有更多分类,可以用滚动式:
    private var scrollableCategoryPicker: some View {
    ScrollView(.horizontal, showsIndicators: false) {
    GlassEffectContainer(spacing: 8) {
    HStack(spacing: 8) {
    ForEach(SmartAlbumCategory.allCases) { category in
    Button {
    withAnimation(.spring(response: 0.3)) {
    selectedCategory = category
    }
    } label: {
    Text(category.rawValue)
    .font(.subheadline.weight(.medium))
    .foregroundStyle(selectedCategory == category ? .primary : .secondary)
    .padding(.horizontal, 16)
    .padding(.vertical, 8)
    }
    .glassEffect(
    selectedCategory == category
    ? .regular.interactive()
    : .regular.tint(.clear),
    in: .capsule
    )
    }
    }
    .padding(.horizontal, 16)
    }
    }
    }
5.  空状态设计
    private var emptyStateView: some View {
    ContentUnavailableView {
    Label("暂无智能相册", systemImage: "square.stack.3d.up.slash")
    } description: {
    Text("系统正在分析您的照片，请稍后再试")
    } actions: {
    Button("刷新") {
    // Refresh action
    }
    .buttonStyle(.glass)
    }
    }
    设计要点总结
    | 元素 | Liquid Glass 处理 | 说明 |
    |------|------------------|------|
    | 分类选择器 | .glassEffect(.regular, in: .capsule) | 整体容器用玻璃,选中项用 .interactive() |
    | 相册卡片 | .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 16)) | 可点击,需要 interactive |
    | 底部工具栏 | 已有 .glassEffect(.regular, in: .capsule) | 保持现有设计 |
    | TabBar | 系统自动处理 | iOS 26 TabView 自带 Glass 效果 |
    交互动画建议
    // 卡片点击反馈
    .scaleEffect(isPressed ? 0.96 : 1.0)
    .animation(.spring(response: 0.2), value: isPressed)
    // 分类切换动画
    .animation(.spring(response: 0.3, dampingFraction: 0.8), value: selectedCategory)
    最终文件结构建议
    Features/SmartAlbum/
    ├── Views/
    │ ├── SmartAlbumView.swift # 主视图
    │ ├── SmartAlbumCard.swift # 相册卡片组件
    │ └── CategoryPickerView.swift # 分类选择器
    ├── Models/
    │ ├── SmartAlbum.swift # 相册模型
    │ └── SmartAlbumCategory.swift # 分类枚举
    └── ViewModels/
    └── SmartAlbumViewModel.swift # 数据管理
    需要我帮你实现具体的代码吗?
