# Easy vs EasySwiftUI 功能对比

本文档对比了原版 `easy` 项目与新版 `EasySwiftUI` 项目的功能差异，列出了需要迁移的功能和页面。

---

## 对比概览

| 项目 | easy (原版) | EasySwiftUI (新版) |
|------|-------------|-------------------|
| 技术栈 | Swift + UIKit + SwiftUI 混合 | 纯 SwiftUI |
| 数据库 | 自定义 SQLite 表 | SwiftData |
| 依赖 | RxSwift, DifferenceKit, Zephyr | 无外部依赖 |
| 多语言 | 7种语言 | 暂无 |
| 平台 | iOS | iOS, macOS, visionOS |

---

## 缺失的功能/页面一览

### 优先级说明
- **P0 (Critical)**: 核心功能，必须实现
- **P1 (High)**: 重要功能，用户常用
- **P2 (Medium)**: 增强功能，提升体验
- **P3 (Low)**: 次要功能，可以延后

---

## 1. 页面/视图 (Pages/Views)

### 1.1 设置页面 (Settings) - P0

| 功能 | easy | EasySwiftUI | 状态 |
|------|------|-------------|------|
| SettingView.swift | 有 | 无 | **缺失** |
| 用户设置界面 | 有 | 无 | **缺失** |

**需要实现:**
```
Features/Setting/
├── Views/
│   └── SettingView.swift
└── ViewModels/
    └── SettingViewModel.swift
```

---

### 1.2 个人中心/我的 (My/Profile) - P1

| 功能 | easy | EasySwiftUI | 状态 |
|------|------|-------------|------|
| MySystemView.swift | 有 | 无 | **缺失** |
| 用户信息展示 | 有 | 无 | **缺失** |

**需要实现:**
```
Features/My/
├── Views/
│   └── MySystemView.swift
└── ViewModels/
    └── MyViewModel.swift
```

---

### 1.3 搜索功能完整实现 - P1

| 功能 | easy | EasySwiftUI | 状态 |
|------|------|-------------|------|
| SearchView.swift | 完整实现 | 仅占位符 | **待完善** |
| AlbumSearchCellView.swift | 有 | 无 | **缺失** |
| 搜索结果展示 | 有 | 无 | **缺失** |
| 搜索历史 | 有 | 无 | **缺失** |

**需要实现:**
- 完善 SearchView 的搜索逻辑
- 添加搜索结果 Cell 组件
- 实现搜索服务

---

### 1.4 相册页面增强 - P2

| 功能 | easy | EasySwiftUI | 状态 |
|------|------|-------------|------|
| EasyTabSelectorView.swift | 有 | 无 | **缺失** |
| AlbumGridPageView.swift | 有 | 无 | **缺失** |
| EasyProgressNoticeView.swift | 有 | 无 | **缺失** |
| ParallaxBannerView.swift | 有 | 无 | **缺失** |
| PhotoSectionHeader.swift | 有 | 无 | **缺失** |

**Parallax Banner** - 视差滚动效果的顶部横幅，可用于展示精选照片

---

## 2. 核心服务 (Core Services)

### 2.1 数据库层 - P0

| 功能 | easy | EasySwiftUI | 状态 |
|------|------|-------------|------|
| DataBase.swift | 自定义 SQLite | SwiftData | 已替代 |
| ThingTable.swift | 有 | PhotoTag.swift | 已替代 |
| ThingIndexTable.swift | 有 | 无 | **需评估** |
| LocationTable.swift | 有 | 无 | **缺失** |
| LocationIndexTable.swift | 有 | 无 | **缺失** |
| LocalAlbumTable.swift | 有 | 使用 PHAssetCollection | 已替代 |
| CustomAlbumTable.swift | 有 | 无 | **缺失** |
| BuiltInTagsTable.swift | 有 | 无 | **缺失** |
| DelectTable.swift | 有 | 无 | **缺失** |

**Location 相关功能缺失** - 需要实现位置索引来支持地点相册

---

### 2.2 照片数据管理 - P1

| 功能 | easy | EasySwiftUI | 状态 |
|------|------|-------------|------|
| PhotoDataManager.swift | 有 | 分散在各 Service | 已替代 |
| GeocodeLocation.swift | 有 | 无 | **缺失** |
| MockPhotoDataLoader.swift | 有 | 无 | **缺失** (用于测试) |

**GeocodeLocation** - 地理编码服务，将坐标转换为地名

---

### 2.3 通知系统 - P2

| 功能 | easy | EasySwiftUI | 状态 |
|------|------|-------------|------|
| NotificationKeys.swift | 有 | 无 | **缺失** |
| NoticeHelper.swift | 有 | 无 | **缺失** |

---

## 3. 工具类 (Utilities)

### 3.1 已缺失工具类

| 工具类 | 用途 | 优先级 | 状态 |
|--------|------|--------|------|
| BackgroundTaskManager.swift | 后台任务管理 | P1 | **缺失** |
| ICloudTool.swift | iCloud 同步 | P1 | **缺失** |
| StoreHelper.swift | 内购管理 | P1 | **缺失** |
| PhotoPrefetchCoordinator.swift | 图片预加载优化 | P2 | **缺失** |
| AlbumHelper.swift | 相册操作辅助 | P2 | **缺失** |
| RateLimiter.swift | 频率限制器 | P2 | **缺失** |
| Log.swift | 日志工具 | P2 | **缺失** |
| UnfairLock.swift | 线程安全锁 | P3 | **缺失** |
| SafeArray.swift | 线程安全数组 | P3 | **缺失** |
| JSONWrap.swift | JSON 处理 | P3 | **缺失** |

---

### 3.2 扩展 (Extensions)

| 扩展 | easy | EasySwiftUI | 状态 |
|------|------|-------------|------|
| View+Extension.swift | 有 | 无 | **缺失** |
| Color.swift | 有 | 无 | **缺失** |
| PHPhotoLibrary+Ext.swift | 有 | 无 | **缺失** |
| UIColor+Ext.swift | 有 | 无 | **缺失** |
| UIScreen+Ext.swift | 有 | 无 | **缺失** |
| CGSize+Ext.swift | 有 | 无 | **缺失** |
| CGFloat+Ext.swift | 有 | 无 | **缺失** |
| CGRect+Ext.swift | 有 | 无 | **缺失** |
| Double+Ext.swift | 有 | 无 | **缺失** |
| Int+Ext.swift | 有 | 无 | **缺失** |
| DispatchQueue+Ext.swift | 有 | 无 | **缺失** |
| DefaultsKeys+Ext.swift | 有 | 无 | **缺失** |
| Zephyr+Sync.swift | 有 | 无 | **缺失** |

---

## 4. 组件 (Components)

### 4.1 缺失组件

| 组件 | 用途 | 优先级 | 状态 |
|------|------|--------|------|
| FloatingTabBarView.swift | 浮动标签栏 | P2 | **缺失** (iOS 26 内置) |
| PhotoAddPickerCell.swift | 照片选择器 Cell | P2 | **缺失** |
| PhotoAddPickerViewController.swift | 照片选择器 | P2 | **缺失** |
| BottomPopup (整套) | 底部弹出面板 | P2 | **缺失** (可用 .sheet) |

**注意**: iOS 26 的 Liquid Glass TabBar 可能已替代 FloatingTabBar

---

## 5. 重要功能模块

### 5.1 地点相册 (Location Albums) - P1

**完全缺失**, 需要实现:

```
Features/LocationAlbum/
├── Views/
│   ├── LocationAlbumView.swift      # 地点相册列表
│   └── LocationMapView.swift        # 地图视图
├── ViewModels/
│   └── LocationAlbumViewModel.swift
├── Services/
│   └── LocationService.swift        # 地理编码服务
└── Models/
    ├── LocationAlbum.swift
    └── LocationData.swift           # SwiftData 模型
```

**功能点:**
- 根据照片 GPS 信息自动分组
- 地理编码转换 (坐标 → 地名)
- 地图展示所有照片位置
- 按国家/城市/地区分层

---

### 5.2 自定义相册 (Custom Albums) - P1

**部分缺失**, 需要增强:

| 功能 | easy | EasySwiftUI | 状态 |
|------|------|-------------|------|
| 创建自定义相册 | 有 | 无 | **缺失** |
| 编辑相册 | 有 | 无 | **缺失** |
| 删除相册 | 有 | 无 | **缺失** |
| 添加照片到相册 | 有 | 无 | **缺失** |
| 从相册移除照片 | 有 | 无 | **缺失** |

---

### 5.3 iCloud 同步 - P1

**完全缺失**, 需要实现:

| 功能 | easy | EasySwiftUI | 状态 |
|------|------|-------------|------|
| Zephyr 库 | 有 | 无 | **缺失** |
| ICloudTool.swift | 有 | 无 | **缺失** |
| 设置同步 | 有 | 无 | **缺失** |
| 识别结果同步 | 有 | 无 | **缺失** |

**SwiftData + CloudKit** 可能是更好的替代方案

---

### 5.4 内购 (In-App Purchase) - P1

**完全缺失**, 需要实现:

| 功能 | easy | EasySwiftUI | 状态 |
|------|------|-------------|------|
| StoreHelper.swift | 有 | 无 | **缺失** |
| 产品配置 | 有 | 无 | **缺失** |
| 购买流程 | 有 | 无 | **缺失** |
| 恢复购买 | 有 | 无 | **缺失** |

**建议使用 StoreKit 2** 实现

---

### 5.5 后台任务 - P1

**完全缺失**, 需要实现:

| 功能 | easy | EasySwiftUI | 状态 |
|------|------|-------------|------|
| BackgroundTaskManager.swift | 有 | 无 | **缺失** |
| 后台识别 | 有 | 无 | **缺失** |
| 任务调度 | 有 | 无 | **缺失** |

---

### 5.6 视频播放 - P2

**完全缺失**, 需要实现:

| 功能 | easy | EasySwiftUI | 状态 |
|------|------|-------------|------|
| 视频播放器 | 有 | 无 | **缺失** |
| 视频缩略图 | 有 | 无 | **缺失** |
| Live Photo 播放 | 有 | 无 | **缺失** |

---

## 6. 多语言支持 (Localization) - P2

**完全缺失**, easy 支持 7 种语言:

| 语言 | 代码 | 状态 |
|------|------|------|
| 英语 | en | **缺失** |
| 德语 | de | **缺失** |
| 西班牙语 | es | **缺失** |
| 法语 | fr | **缺失** |
| 日语 | ja | **缺失** |
| 韩语 | ko | **缺失** |
| 简体中文 | zh-Hans | **缺失** |

**需要创建 Localizable.xcstrings 文件**

---

## 7. 实现优先级建议

### Phase 1 - 核心功能 (P0)
1. **SettingView** - 设置页面
2. **Location 数据层** - LocationData SwiftData 模型

### Phase 2 - 重要功能 (P1)
1. **SearchView 完善** - 完整搜索功能
2. **MySystemView** - 个人中心
3. **LocationAlbum** - 地点相册
4. **Custom Album 管理** - 创建/编辑/删除
5. **iCloud 同步** - SwiftData + CloudKit
6. **内购系统** - StoreKit 2
7. **后台任务** - BGTaskScheduler
8. **GeocodeLocation** - 地理编码服务

### Phase 3 - 增强功能 (P2)
1. **多语言支持** - 7种语言
2. **视频播放** - AVPlayer 集成
3. **Parallax Banner** - 视差效果
4. **PhotoSectionHeader** - 分区头
5. **通知系统** - NotificationCenter 封装
6. **日志系统** - Log 工具

### Phase 4 - 优化功能 (P3)
1. **PhotoPrefetchCoordinator** - 预加载优化
2. **RateLimiter** - 频率限制
3. **线程安全工具** - UnfairLock, SafeArray
4. **扩展库** - 各种便捷扩展

---

## 8. 已在 EasySwiftUI 中实现的功能

以下功能已经完成,无需迁移:

| 功能 | 状态 | 备注 |
|------|------|------|
| 照片网格 | 完成 | 4列布局 |
| 多选模式 | 完成 | 带工具栏 |
| 照片详情 | 完成 | 缩放/平移/分页 |
| 缩略图导航条 | 完成 | ThumbnailScrubber |
| 智能相册 - Category | 完成 | 8个 AI 分类 |
| 智能相册 - Things | 完成 | Vision 标签 |
| 智能相册 - Types | 完成 | 15种系统类型 |
| Vision 识别 | 完成 | 两阶段识别 |
| 本地相册 | 完成 | 用户相册展示 |
| 权限处理 | 完成 | 请求/拒绝状态 |
| Liquid Glass UI | 完成 | iOS 26 特性 |

---

## 9. 技术债务 & 改进建议

### 需要改进的现有功能

| 功能 | 问题 | 建议 |
|------|------|------|
| PhotoLibraryService | 没有错误处理 | 添加 Result 类型返回 |
| 识别服务 | 没有持久化进度 | 添加断点续传 |
| 缓存管理 | 没有内存限制 | 添加 LRU 缓存策略 |
| 图片加载 | 没有取消机制 | 添加 Task 取消支持 |

### 架构改进建议

1. **统一依赖注入** - 使用 Environment 或 @Observable
2. **错误处理标准化** - 定义 AppError 类型
3. **测试覆盖** - 添加单元测试和 UI 测试
4. **性能监控** - 添加 MetricKit 集成

---

## 总结

### 缺失功能统计

| 优先级 | 数量 | 主要功能 |
|--------|------|----------|
| P0 | 2 | 设置页面, Location 数据层 |
| P1 | 8 | 搜索, 个人中心, 地点相册, 自定义相册, iCloud, 内购, 后台任务, 地理编码 |
| P2 | 6+ | 多语言, 视频播放, UI增强, 通知系统, 日志 |
| P3 | 4+ | 各种工具类和扩展 |

### 工作量估算

| 阶段 | 预计时间 | 说明 |
|------|----------|------|
| Phase 1 | 2-3 天 | 设置页面 + Location 模型 |
| Phase 2 | 2-3 周 | 核心功能迁移 |
| Phase 3 | 1-2 周 | 增强功能 |
| Phase 4 | 3-5 天 | 优化和工具类 |

**总计**: 约 4-6 周完成全部迁移
