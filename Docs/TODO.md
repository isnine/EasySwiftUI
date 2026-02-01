# EasySwiftUI 功能迁移 TODO

本文档跟踪从 `easy` 项目迁移到 `EasySwiftUI` 的所有待办功能。

---

## 进度概览

| 阶段 | 进度 | 预计时间 |
|------|------|----------|
| Phase 1 - 核心功能 | 2/2 | 2-3 天 |
| Phase 2 - 重要功能 | 4/8 | 2-3 周 |
| Phase 3 - 增强功能 | 0/4 | 1-2 周 |
| Phase 4 - 优化功能 | 0/2 | 3-5 天 |

---

## Phase 1 - 核心功能 (P0)

### 1.1 设置页面 (SettingView)
- **状态**: [x] 已完成
- **优先级**: P0
- **预计时间**: 1 天
- **设计文档**: [SettingView.md](./Migration/SettingView.md)
- **完成日期**: 2026-02-01

**功能点:**
- [x] 应用介绍区域
- [x] 反馈邮件入口
- [x] App Store 评价入口 (使用 SwiftUI @Environment(\.requestReview))
- [x] 捐赠/打赏入口 (StoreKit 2 实现)
- [x] 版本信息显示

---

### 1.2 地点数据层 (Location Data Layer)
- **状态**: [x] 已完成
- **优先级**: P0
- **预计时间**: 1 天
- **设计文档**: [LocationAlbum.md](./Migration/LocationAlbum.md)
- **完成日期**: 2026-02-01

**功能点:**
- [x] LocationData SwiftData 模型
- [x] PhotoLocationIndex SwiftData 模型 (带 GeocodeStatus)
- [x] LocationService 地理编码服务 (带指数退避策略)
- [x] LocationAlbumViewModel (城市级分组)
- [x] 照片-地点关联索引

---

## Phase 2 - 重要功能 (P1)

### 2.1 搜索功能 (SearchView)
- **状态**: [x] 已完成
- **优先级**: P1
- **预计时间**: 2 天
- **设计文档**: [SearchView.md](./Migration/SearchView.md)
- **完成日期**: 2026-02-01

**功能点:**
- [x] 搜索栏 UI (使用 iOS Tab role: .search)
- [x] 防抖搜索逻辑 (200ms debounce)
- [x] 搜索结果网格 (2列 LazyVGrid)
- [x] 搜索结果 Cell 组件 (带封面图、类型徽章)
- [x] 空状态提示 (ContentUnavailableView)
- [x] 支持搜索分类相册 (Category)
- [x] 支持搜索标签相册 (Things/Tags)
- [x] 支持搜索本地相册 (Local Albums)

---

### 2.2 个人中心 (MySystemView)
- **状态**: [ ] 待开始
- **优先级**: P1
- **预计时间**: 2 天
- **设计文档**: [MySystemView.md](./Migration/MySystemView.md)

**功能点:**
- [ ] 系统相册网格
- [ ] 新建相册入口
- [ ] 设置页面导航
- [ ] 相册变更订阅

---

### 2.3 地点相册 (LocationAlbum)
- **状态**: [x] 已完成
- **优先级**: P1
- **预计时间**: 3 天
- **设计文档**: [LocationAlbum.md](./Migration/LocationAlbum.md)
- **完成日期**: 2026-02-01

**功能点:**
- [x] 地理编码服务 (LocationService with GeocodeService)
- [x] 地点相册列表视图 (集成在 SmartAlbumView 中)
- [x] 地点相册 ViewModel (LocationAlbumViewModel)
- [x] 反向地理编码 (坐标→地名)
- [x] 频率限制 & 错误处理 (指数退避策略)

---

### 2.4 iCloud 同步
- **状态**: [ ] 待开始
- **优先级**: P1
- **预计时间**: 2 天
- **设计文档**: [iCloudSync.md](./Migration/iCloudSync.md)

**功能点:**
- [ ] SwiftData + CloudKit 集成
- [ ] 识别结果同步
- [ ] 用户设置同步
- [ ] 冲突解决策略

---

### 2.5 内购系统 (In-App Purchase)
- **状态**: [ ] 待开始
- **优先级**: P1
- **预计时间**: 2 天
- **设计文档**: [InAppPurchase.md](./Migration/InAppPurchase.md)

**功能点:**
- [ ] StoreKit 2 集成
- [ ] 产品加载
- [ ] 购买流程
- [ ] 交易验证
- [ ] 错误处理

---

### 2.6 后台任务 (BackgroundTask)
- **状态**: [ ] 待开始
- **优先级**: P1
- **预计时间**: 2 天
- **设计文档**: [BackgroundTask.md](./Migration/BackgroundTask.md)

**功能点:**
- [ ] BGTaskScheduler 注册
- [ ] BGContinuedProcessingTask (iOS 26+)
- [ ] BGProcessingTask (iOS 13-25)
- [ ] Legacy 后台任务支持
- [ ] 识别任务集成

---

### 2.7 自定义相册管理 (CustomAlbum)
- **状态**: [ ] 待开始
- **优先级**: P1
- **预计时间**: 2 天
- **设计文档**: [CustomAlbum.md](./Migration/CustomAlbum.md)

**功能点:**
- [ ] 创建相册 Alert
- [ ] PHAssetCollection 操作
- [ ] 添加照片到相册
- [ ] 从相册移除照片
- [ ] 删除相册

---

### 2.8 地理编码服务 (GeocodeLocation)
- **状态**: [x] 已完成
- **优先级**: P1
- **预计时间**: 1 天
- **设计文档**: [LocationAlbum.md](./Migration/LocationAlbum.md)
- **完成日期**: 2026-02-01

**功能点:**
- [x] CLGeocoder 反向地理编码
- [x] 后台队列处理 (async/await)
- [x] 频率限制 (500ms 间隔，避免 API 限制)
- [x] 错误重试策略 (指数退避，最大 64 秒)

---

## Phase 3 - 增强功能 (P2)

### 3.1 多语言支持 (Localization)
- **状态**: [ ] 待开始
- **优先级**: P2
- **预计时间**: 3 天
- **设计文档**: [Localization.md](./Migration/Localization.md)

**目标语言:**
- [ ] 英语 (en)
- [ ] 简体中文 (zh-Hans)
- [ ] 日语 (ja)
- [ ] 韩语 (ko)
- [ ] 德语 (de)
- [ ] 法语 (fr)
- [ ] 西班牙语 (es)

---

### 3.2 视频播放 (VideoPlayer)
- **状态**: [ ] 待开始
- **优先级**: P2
- **预计时间**: 2 天
- **设计文档**: [VideoPlayer.md](./Migration/VideoPlayer.md)

**功能点:**
- [ ] AVPlayer 集成
- [ ] 视频缩略图生成
- [ ] 播放控制 UI
- [ ] Live Photo 播放

---

### 3.3 UI 增强组件
- **状态**: [ ] 待开始
- **优先级**: P2
- **预计时间**: 2 天

**功能点:**
- [ ] ParallaxBannerView (视差横幅)
- [ ] PhotoSectionHeader (分区头)
- [ ] 进度通知视图

---

### 3.4 通知系统 (NoticeHelper)
- **状态**: [ ] 待开始
- **优先级**: P2
- **预计时间**: 1 天

**功能点:**
- [ ] Toast 提示
- [ ] 成功/错误/警告样式
- [ ] 触感反馈

---

## Phase 4 - 优化功能 (P3)

### 4.1 性能优化工具
- **状态**: [ ] 待开始
- **优先级**: P3
- **预计时间**: 2 天

**功能点:**
- [ ] PhotoPrefetchCoordinator (预加载)
- [ ] RateLimiter (频率限制)
- [ ] 内存使用监控

---

### 4.2 工具类库
- **状态**: [ ] 待开始
- **优先级**: P3
- **预计时间**: 1 天

**功能点:**
- [ ] Log 日志工具
- [ ] UnfairLock 线程安全锁
- [ ] SafeArray 线程安全数组
- [ ] 各种 Extension

---

## 文档索引

| 功能 | 设计文档 | 状态 |
|------|----------|------|
| 设置页面 | [SettingView.md](./Migration/SettingView.md) | ✅ 已完成 |
| 地点相册 | [LocationAlbum.md](./Migration/LocationAlbum.md) | ✅ 已完成 |
| 搜索功能 | [SearchView.md](./Migration/SearchView.md) | ✅ 已完成 |
| 个人中心 | [MySystemView.md](./Migration/MySystemView.md) | 待实现 |
| iCloud同步 | [iCloudSync.md](./Migration/iCloudSync.md) | 待实现 |
| 内购系统 | [InAppPurchase.md](./Migration/InAppPurchase.md) | 待实现 |
| 后台任务 | [BackgroundTask.md](./Migration/BackgroundTask.md) | 待实现 |
| 自定义相册 | [CustomAlbum.md](./Migration/CustomAlbum.md) | 待实现 |
| 多语言 | [Localization.md](./Migration/Localization.md) | 待实现 |
| 视频播放 | [VideoPlayer.md](./Migration/VideoPlayer.md) | 待实现 |

---

## 更新日志

| 日期 | 更新内容 |
|------|----------|
| 2026-02-01 | 确认地点数据层 (Location Data Layer) 已完成 - Phase 1 全部完成 |
| 2026-02-01 | 确认设置页面 (SettingView) 已完成 |
| 2026-02-01 | 完成搜索功能 (SearchView) |
| 2026-02-01 | 初始化 TODO 列表 |
