# 后台任务设计文档

本文档描述如何在 EasySwiftUI 中实现后台任务功能，参考 easy 项目的实现。

---

## 1. 功能概述

后台任务允许照片识别在应用进入后台后继续执行。

### 功能点
- BGTaskScheduler 注册
- BGContinuedProcessingTask (iOS 26+)
- BGProcessingTask (iOS 13-25)
- Legacy 后台任务支持
- 识别任务集成

---

## 2. Easy 项目实现分析

### 2.1 文件位置
```
easy/Util/BackgroundTaskManager.swift
```

### 2.2 核心实现

```swift
import BackgroundTasks
import UIKit

final class BackgroundTaskManager {
    static let shared = BackgroundTaskManager()
    
    // 任务标识符 (需要在 Info.plist 中注册)
    static let recognitionTaskIdentifier = "com.easy.photoRecognition"
    
    private var currentTask: BGTask?
    private(set) var isRecognitionRunning = false
    private var expirationHandler: (() -> Void)?
    private var legacyBackgroundTaskID: UIBackgroundTaskIdentifier = .invalid
    
    private init() {}
    
    // MARK: - 注册后台任务 (在 App 启动时调用)
    
    func registerBackgroundTasks() {
        if #available(iOS 26.0, *) {
            // iOS 26+: 使用 BGContinuedProcessingTask
            BGTaskScheduler.shared.register(
                forTaskWithIdentifier: Self.recognitionTaskIdentifier,
                using: nil
            ) { [weak self] task in
                self?.handleContinuedProcessingTask(task as! BGContinuedProcessingTask)
            }
        } else {
            // iOS 13-25: 使用 BGProcessingTask
            BGTaskScheduler.shared.register(
                forTaskWithIdentifier: Self.recognitionTaskIdentifier,
                using: nil
            ) { [weak self] task in
                self?.handleProcessingTask(task as! BGProcessingTask)
            }
        }
    }
    
    // MARK: - 请求后台处理时间
    
    func requestContinuedProcessing(expirationHandler: @escaping () -> Void) {
        self.expirationHandler = expirationHandler
        isRecognitionRunning = true
        
        if #available(iOS 26.0, *) {
            // iOS 26+: BGContinuedProcessingTaskRequest
            let request = BGContinuedProcessingTaskRequest(
                identifier: Self.recognitionTaskIdentifier,
                title: "照片识别",
                subtitle: "正在分类您的照片"
            )
            
            do {
                try BGTaskScheduler.shared.submit(request)
            } catch {
                // 回退到 legacy 方式
                requestLegacyBackgroundTime(expirationHandler: expirationHandler)
            }
        } else {
            requestLegacyBackgroundTime(expirationHandler: expirationHandler)
        }
    }
    
    // MARK: - 标记任务完成
    
    func markRecognitionCompleted() {
        isRecognitionRunning = false
        
        if let task = currentTask {
            task.setTaskCompleted(success: true)
            currentTask = nil
        }
        
        endLegacyBackgroundTask()
    }
    
    // MARK: - 取消任务
    
    func cancelRecognitionTask() {
        isRecognitionRunning = false
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.recognitionTaskIdentifier)
        endLegacyBackgroundTask()
    }
    
    // MARK: - Task Handlers
    
    @available(iOS 26.0, *)
    private func handleContinuedProcessingTask(_ task: BGContinuedProcessingTask) {
        currentTask = task
        
        task.expirationHandler = { [weak self] in
            self?.expirationHandler?()
            self?.isRecognitionRunning = false
            task.setTaskCompleted(success: false)
        }
    }
    
    private func handleProcessingTask(_ task: BGProcessingTask) {
        currentTask = task
        
        task.expirationHandler = { [weak self] in
            self?.expirationHandler?()
            self?.isRecognitionRunning = false
            task.setTaskCompleted(success: false)
        }
    }
    
    // MARK: - Legacy Support (约 30 秒后台时间)
    
    private func requestLegacyBackgroundTime(expirationHandler: @escaping () -> Void) {
        legacyBackgroundTaskID = UIApplication.shared.beginBackgroundTask(
            withName: "PhotoRecognition"
        ) { [weak self] in
            expirationHandler()
            self?.endLegacyBackgroundTask()
        }
    }
    
    func endLegacyBackgroundTask() {
        if legacyBackgroundTaskID != .invalid {
            UIApplication.shared.endBackgroundTask(legacyBackgroundTaskID)
            legacyBackgroundTaskID = .invalid
        }
    }
}
```

---

## 3. EasySwiftUI 实现方案

### 3.1 文件结构
```
Services/
└── BackgroundTaskService.swift
```

### 3.2 Info.plist 配置

```xml
<key>BGTaskSchedulerPermittedIdentifiers</key>
<array>
    <string>com.zanderwang.EasySwiftUI.photoRecognition</string>
</array>
```

### 3.3 BackgroundTaskService

```swift
// Services/BackgroundTaskService.swift
import BackgroundTasks
import UIKit

@Observable
final class BackgroundTaskService {
    static let shared = BackgroundTaskService()
    
    // MARK: - Constants
    
    static let recognitionTaskIdentifier = "com.zanderwang.EasySwiftUI.photoRecognition"
    
    // MARK: - Properties
    
    private(set) var isBackgroundProcessingActive = false
    
    private var currentTask: BGTask?
    private var expirationHandler: (() -> Void)?
    private var legacyTaskID: UIBackgroundTaskIdentifier = .invalid
    
    private init() {}
    
    // MARK: - Registration
    
    /// 在 App 启动时调用
    func registerTasks() {
        if #available(iOS 26.0, *) {
            BGTaskScheduler.shared.register(
                forTaskWithIdentifier: Self.recognitionTaskIdentifier,
                using: nil
            ) { [weak self] task in
                self?.handleContinuedTask(task as! BGContinuedProcessingTask)
            }
            print("[BackgroundTask] Registered BGContinuedProcessingTask (iOS 26+)")
        } else {
            BGTaskScheduler.shared.register(
                forTaskWithIdentifier: Self.recognitionTaskIdentifier,
                using: nil
            ) { [weak self] task in
                self?.handleProcessingTask(task as! BGProcessingTask)
            }
            print("[BackgroundTask] Registered BGProcessingTask (iOS < 26)")
        }
    }
    
    // MARK: - Request Background Time
    
    /// 请求后台处理时间
    /// - Parameter onExpiration: 系统即将终止任务时的回调，应保存进度
    func requestBackgroundTime(onExpiration: @escaping () -> Void) {
        expirationHandler = onExpiration
        isBackgroundProcessingActive = true
        
        if #available(iOS 26.0, *) {
            submitContinuedProcessingRequest()
        } else {
            requestLegacyBackgroundTime()
        }
    }
    
    @available(iOS 26.0, *)
    private func submitContinuedProcessingRequest() {
        let request = BGContinuedProcessingTaskRequest(
            identifier: Self.recognitionTaskIdentifier,
            title: NSLocalizedString("Photo Recognition", comment: ""),
            subtitle: NSLocalizedString("Classifying your photos", comment: "")
        )
        
        do {
            try BGTaskScheduler.shared.submit(request)
            print("[BackgroundTask] Submitted BGContinuedProcessingTaskRequest")
        } catch {
            print("[BackgroundTask] Failed to submit: \(error)")
            requestLegacyBackgroundTime()
        }
    }
    
    // MARK: - Complete/Cancel
    
    /// 标记任务完成
    func markCompleted() {
        isBackgroundProcessingActive = false
        
        currentTask?.setTaskCompleted(success: true)
        currentTask = nil
        
        endLegacyTask()
        print("[BackgroundTask] Marked as completed")
    }
    
    /// 取消任务
    func cancel() {
        isBackgroundProcessingActive = false
        
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.recognitionTaskIdentifier)
        currentTask?.setTaskCompleted(success: false)
        currentTask = nil
        
        endLegacyTask()
        print("[BackgroundTask] Cancelled")
    }
    
    // MARK: - Task Handlers
    
    @available(iOS 26.0, *)
    private func handleContinuedTask(_ task: BGContinuedProcessingTask) {
        currentTask = task
        print("[BackgroundTask] Handling BGContinuedProcessingTask")
        
        task.expirationHandler = { [weak self] in
            print("[BackgroundTask] Task expiring, saving progress...")
            self?.expirationHandler?()
            self?.isBackgroundProcessingActive = false
            task.setTaskCompleted(success: false)
        }
    }
    
    private func handleProcessingTask(_ task: BGProcessingTask) {
        currentTask = task
        print("[BackgroundTask] Handling BGProcessingTask")
        
        task.expirationHandler = { [weak self] in
            print("[BackgroundTask] Task expiring...")
            self?.expirationHandler?()
            self?.isBackgroundProcessingActive = false
            task.setTaskCompleted(success: false)
        }
    }
    
    // MARK: - Legacy Support
    
    private func requestLegacyBackgroundTime() {
        legacyTaskID = UIApplication.shared.beginBackgroundTask(
            withName: "PhotoRecognition"
        ) { [weak self] in
            print("[BackgroundTask] Legacy background time expiring...")
            self?.expirationHandler?()
            self?.endLegacyTask()
        }
        
        if legacyTaskID != .invalid {
            print("[BackgroundTask] Started legacy background task")
        }
    }
    
    private func endLegacyTask() {
        if legacyTaskID != .invalid {
            UIApplication.shared.endBackgroundTask(legacyTaskID)
            legacyTaskID = .invalid
            print("[BackgroundTask] Ended legacy background task")
        }
    }
}

// MARK: - Scene Lifecycle

extension BackgroundTaskService {
    func handleSceneDidEnterBackground() {
        guard isBackgroundProcessingActive else { return }
        print("[BackgroundTask] Scene entered background while processing")
    }
    
    func handleSceneWillEnterForeground() {
        print("[BackgroundTask] Scene will enter foreground")
    }
}
```

### 3.4 App 集成

```swift
// EasySwiftUIApp.swift
import SwiftUI
import BackgroundTasks

@main
struct EasySwiftUIApp: App {
    @Environment(\.scenePhase) private var scenePhase
    
    init() {
        // 注册后台任务
        BackgroundTaskService.shared.registerTasks()
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .onChange(of: scenePhase) { _, newPhase in
            switch newPhase {
            case .background:
                BackgroundTaskService.shared.handleSceneDidEnterBackground()
            case .active:
                BackgroundTaskService.shared.handleSceneWillEnterForeground()
            default:
                break
            }
        }
    }
}
```

### 3.5 与识别服务集成

```swift
// 在 PhotoRecognitionService 中使用
func startRecognition(photos: [PHAsset]) async {
    // 请求后台时间
    BackgroundTaskService.shared.requestBackgroundTime { [weak self] in
        // 系统即将终止，保存进度
        self?.saveProgress()
    }
    
    defer {
        // 识别完成，标记任务完成
        BackgroundTaskService.shared.markCompleted()
    }
    
    // 执行识别...
    for (index, asset) in photos.enumerated() {
        guard !Task.isCancelled else { break }
        
        await recognizePhoto(asset)
        progress = Double(index + 1) / Double(photos.count)
    }
}

private func saveProgress() {
    // 保存当前进度到 UserDefaults 或 SwiftData
    // 以便下次恢复
}
```

---

## 4. iOS 26 BGContinuedProcessingTask

iOS 26 引入了 `BGContinuedProcessingTask`，专为需要持续处理的任务设计：

### 特点
- 显示在系统 UI 中 (Live Activity 风格)
- 用户可见任务进度
- 更长的后台执行时间
- 支持 title 和 subtitle

### 使用场景
- 照片/视频处理
- 大文件下载
- 数据同步

---

## 5. 调试技巧

### 5.1 模拟后台任务触发

```swift
// 在 Xcode 控制台中执行
e -l objc -- (void)[[BGTaskScheduler sharedScheduler] _simulateLaunchForTaskWithIdentifier:@"com.zanderwang.EasySwiftUI.photoRecognition"]
```

### 5.2 检查任务注册

```swift
// 在 App 启动后检查
BGTaskScheduler.shared.getPendingTaskRequests { requests in
    print("Pending tasks: \(requests)")
}
```

---

## 6. 注意事项

### 6.1 任务限制
- 系统会根据电量、网络等条件决定执行时间
- 不保证任务一定会执行
- 应该保存进度以支持断点续传

### 6.2 Info.plist
- 必须在 `BGTaskSchedulerPermittedIdentifiers` 中注册任务 ID
- ID 必须与代码中的一致

### 6.3 测试
- 使用真机测试
- 模拟器不支持所有后台任务类型

---

## 7. 参考文件

- `temp_easy_ref/BackgroundTaskManager.swift`
- Apple BGTaskScheduler 文档
