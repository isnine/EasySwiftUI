# iCloud 同步设计文档

本文档描述如何在 EasySwiftUI 中实现 iCloud 同步功能，参考 easy 项目的实现。

---

## 1. 功能概述

iCloud 同步用于在用户的多个设备之间同步应用数据。

### 同步内容
- 识别结果 (PhotoTag)
- 用户设置
- 地点相册数据

---

## 2. Easy 项目实现分析

### 2.1 使用的库

Easy 项目使用 **Zephyr** 库来同步 UserDefaults 到 iCloud。

```swift
// easy/Third/Zephyr.swift - Zephyr 库
// easy/Extension/Zephyr+Sync.swift - 同步配置
```

### 2.2 同步配置

```swift
extension Zephyr {
    private static let syncKeys = [
        DefaultsKeys.locationAlbumsKey,   // 地点相册
        DefaultsKeys.customAlbumsKey,     // 自定义相册
        DefaultsKeys.syncTimeKey          // 同步时间戳
    ]
    
    static func syncToiCloud() {
        Zephyr.shared.syncSpecificKeys(keys: syncKeys, dataStore: .local)
    }
    
    static func syncFromiCloud() {
        Zephyr.shared.syncSpecificKeys(keys: syncKeys, dataStore: .remote)
    }
}
```

### 2.3 ICloudTool (文件同步)

```swift
// easy/Util/ICloudTool.swift
class ICloudTool {
    // 从 iCloud 下载文件到本地
    static func downloadFromICloud(fileName name: String, saveTo filePath: String) {
        let manager = FileManager.default
        
        guard let iCloudUrl = iCloudFilePath(byName: name),
              manager.isUbiquitousItem(at: iCloudUrl) else {
            return
        }
        
        let coordinator = NSFileCoordinator(filePresenter: nil)
        coordinator.coordinate(readingItemAt: iCloudUrl, options: [], error: nil) { newURL in
            let data = try? Data(contentsOf: iCloudUrl)
            manager.createFile(atPath: filePath, contents: data, attributes: nil)
        }
    }
    
    // 上传本地文件到 iCloud
    static func uploadToICloud(_ name: String, withLocalFile file: String) {
        guard let iCloudUrl = iCloudFilePath(byName: name) else { return }
        
        let localFilePath = NSHomeDirectory() + "/Documents/" + file
        let manager = FileManager.default
        
        if manager.isUbiquitousItem(at: iCloudUrl) {
            // 已存在，直接写入
            try? Data(contentsOf: URL(fileURLWithPath: localFilePath))
                .write(to: iCloudUrl, options: .atomic)
        } else {
            // 不存在，设为 ubiquitous
            try? manager.setUbiquitous(true, itemAt: URL(fileURLWithPath: localFilePath), destinationURL: iCloudUrl)
        }
    }
    
    private static func iCloudFilePath(byName name: String?) -> URL? {
        let manager = FileManager.default
        guard let url = manager.url(forUbiquityContainerIdentifier: nil) else {
            return nil  // iCloud 未启用
        }
        return URL(string: "\(url)\(name ?? "")")
    }
}
```

---

## 3. EasySwiftUI 实现方案

### 3.1 推荐方案: SwiftData + CloudKit

EasySwiftUI 使用 SwiftData，可以直接集成 CloudKit 实现自动同步。

### 3.2 配置步骤

#### 1. 启用 CloudKit

在 Xcode 中:
1. 选择项目 → Signing & Capabilities
2. 添加 "iCloud" capability
3. 勾选 "CloudKit"
4. 创建或选择一个 Container (如 `iCloud.com.zanderwang.EasySwiftUI`)

#### 2. 配置 SwiftData ModelContainer

```swift
// EasySwiftUIApp.swift
import SwiftUI
import SwiftData

@main
struct EasySwiftUIApp: App {
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            PhotoTag.self,
            LocationData.self,
            PhotoLocationIndex.self,
            UserSettings.self
        ])
        
        let modelConfiguration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false,
            cloudKitDatabase: .automatic  // 启用 CloudKit 同步
        )
        
        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()
    
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(sharedModelContainer)
    }
}
```

### 3.3 UserSettings Model (用于同步设置)

```swift
// Models/UserSettings.swift
import SwiftData

@Model
final class UserSettings {
    @Attribute(.unique) var key: String
    var value: String
    var updatedAt: Date = Date()
    
    init(key: String, value: String) {
        self.key = key
        self.value = value
    }
}

// 使用示例
extension UserSettings {
    static let recognitionEnabledKey = "recognition_enabled"
    static let lastSyncTimeKey = "last_sync_time"
}
```

### 3.4 同步服务

```swift
// Services/CloudSyncService.swift
import SwiftData
import CloudKit

@Observable
final class CloudSyncService {
    private(set) var isSyncing = false
    private(set) var lastSyncTime: Date?
    private(set) var syncStatus: SyncStatus = .idle
    
    enum SyncStatus {
        case idle
        case syncing
        case success
        case error(String)
    }
    
    private let modelContext: ModelContext
    
    init(modelContext: ModelContext) {
        self.modelContext = modelContext
        checkCloudKitStatus()
    }
    
    /// 检查 iCloud 状态
    func checkCloudKitStatus() {
        CKContainer.default().accountStatus { [weak self] status, error in
            DispatchQueue.main.async {
                switch status {
                case .available:
                    self?.syncStatus = .idle
                case .noAccount:
                    self?.syncStatus = .error("未登录 iCloud")
                case .restricted:
                    self?.syncStatus = .error("iCloud 受限")
                case .couldNotDetermine:
                    self?.syncStatus = .error("无法确定 iCloud 状态")
                case .temporarilyUnavailable:
                    self?.syncStatus = .error("iCloud 暂时不可用")
                @unknown default:
                    break
                }
            }
        }
    }
    
    /// 手动触发同步 (SwiftData + CloudKit 通常自动同步)
    func forceSync() async {
        isSyncing = true
        syncStatus = .syncing
        
        defer {
            isSyncing = false
        }
        
        do {
            // SwiftData 会自动同步，这里只需要保存
            try modelContext.save()
            
            // 更新同步时间
            lastSyncTime = Date()
            syncStatus = .success
        } catch {
            syncStatus = .error(error.localizedDescription)
        }
    }
}
```

### 3.5 同步状态 UI

```swift
// Components/SyncStatusView.swift
import SwiftUI

struct SyncStatusView: View {
    let status: CloudSyncService.SyncStatus
    let lastSyncTime: Date?
    
    var body: some View {
        HStack(spacing: 8) {
            statusIcon
            statusText
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }
    
    @ViewBuilder
    private var statusIcon: some View {
        switch status {
        case .idle:
            Image(systemName: "checkmark.icloud")
        case .syncing:
            ProgressView()
                .controlSize(.small)
        case .success:
            Image(systemName: "checkmark.icloud.fill")
                .foregroundStyle(.green)
        case .error:
            Image(systemName: "exclamationmark.icloud")
                .foregroundStyle(.red)
        }
    }
    
    private var statusText: Text {
        switch status {
        case .idle:
            if let time = lastSyncTime {
                return Text("上次同步: \(time, style: .relative)")
            } else {
                return Text("iCloud 已连接")
            }
        case .syncing:
            return Text("正在同步...")
        case .success:
            return Text("同步完成")
        case .error(let message):
            return Text(message)
        }
    }
}
```

---

## 4. 文件结构

```
Services/
└── CloudSyncService.swift

Models/
└── UserSettings.swift

Components/
└── SyncStatusView.swift
```

---

## 5. 注意事项

### 5.1 CloudKit 限制
- 免费 iCloud 存储有限
- 大量数据可能导致同步延迟
- 需要处理冲突情况

### 5.2 隐私考虑
- 用户照片本身不会同步 (只同步元数据)
- 识别结果包含照片标签信息
- 需要在隐私政策中说明

### 5.3 错误处理
- 检查 iCloud 账户状态
- 处理网络错误
- 提供同步状态反馈

### 5.4 Info.plist 配置

```xml
<key>NSUbiquitousContainers</key>
<dict>
    <key>iCloud.com.zanderwang.EasySwiftUI</key>
    <dict>
        <key>NSUbiquitousContainerIsDocumentScopePublic</key>
        <false/>
        <key>NSUbiquitousContainerSupportedFolderLevels</key>
        <string>Any</string>
        <key>NSUbiquitousContainerName</key>
        <string>EasySwiftUI</string>
    </dict>
</dict>
```

---

## 6. 参考文件

- `temp_easy_ref/ICloudTool.swift`
- `temp_easy_ref/Zephyr.swift`
- `temp_easy_ref/Zephyr+Sync.swift`
