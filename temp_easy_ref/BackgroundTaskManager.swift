//
//  BackgroundTaskManager.swift
//  easy
//
//  Created by Zander Wang on 2026/01/20.
//  Copyright © 2026 nine. All rights reserved.
//

import BackgroundTasks
import UIKit

/// 后台任务管理器
/// 使用 BGContinuedProcessingTask (iOS 26+) 或 BGProcessingTask (iOS 13+) 支持照片识别在后台继续执行
final class BackgroundTaskManager {
  static let shared = BackgroundTaskManager()

  // MARK: - Constants

  /// 后台任务标识符 (需要与 Info.plist 中的 BGTaskSchedulerPermittedIdentifiers 匹配)
  static let recognitionTaskIdentifier = "com.easy.photoRecognition"

  // MARK: - Properties

  /// 当前活跃的后台任务
  private var currentTask: BGTask?

  /// 识别任务是否正在运行
  private(set) var isRecognitionRunning = false

  /// 用于通知任务被系统终止
  private var expirationHandler: (() -> Void)?

  private init() {}

  // MARK: - Task Registration

  /// 注册后台任务处理器 (在 AppDelegate didFinishLaunchingWithOptions 中调用)
  func registerBackgroundTasks() {
    // 注册 BGContinuedProcessingTask (iOS 26+) 或 BGProcessingTask (iOS 13+)
    if #available(iOS 26.0, *) {
      BGTaskScheduler.shared.register(
        forTaskWithIdentifier: Self.recognitionTaskIdentifier,
        using: nil
      ) { [weak self] task in
        self?.handleContinuedProcessingTask(task as! BGContinuedProcessingTask)
      }
      logger.info("[BackgroundTask] Registered BGContinuedProcessingTask handler (iOS 26+)")
    } else {
      // iOS 13-25 使用 BGProcessingTask
      BGTaskScheduler.shared.register(
        forTaskWithIdentifier: Self.recognitionTaskIdentifier,
        using: nil
      ) { [weak self] task in
        self?.handleProcessingTask(task as! BGProcessingTask)
      }
      logger.info("[BackgroundTask] Registered BGProcessingTask handler (iOS < 26)")
    }
  }

  // MARK: - Task Scheduling

  /// 请求后台持续处理任务 (在开始识别前调用)
  /// - Parameter expirationHandler: 系统即将终止任务时的回调
  func requestContinuedProcessing(expirationHandler: @escaping () -> Void) {
    self.expirationHandler = expirationHandler
    isRecognitionRunning = true

    if #available(iOS 26.0, *) {
      // iOS 26+: 使用 BGContinuedProcessingTaskRequest
      let request = BGContinuedProcessingTaskRequest(
        identifier: Self.recognitionTaskIdentifier,
        title: NSLocalizedString("Photo Recognition", comment: "Background task title"),
        subtitle: NSLocalizedString("Classifying your photos", comment: "Background task subtitle")
      )

      do {
        try BGTaskScheduler.shared.submit(request)
        logger.info("[BackgroundTask] Submitted BGContinuedProcessingTaskRequest")
      } catch {
        logger.error("[BackgroundTask] Failed to submit task request: \(error.localizedDescription)")
        // 回退到 legacy 方式
        requestLegacyBackgroundTime(expirationHandler: expirationHandler)
      }
    } else {
      // iOS < 26: 使用 beginBackgroundTask 获取额外的后台时间
      requestLegacyBackgroundTime(expirationHandler: expirationHandler)
    }
  }

  /// 标记识别任务完成
  func markRecognitionCompleted() {
    isRecognitionRunning = false

    if let task = currentTask {
      task.setTaskCompleted(success: true)
      currentTask = nil
      logger.info("[BackgroundTask] Task marked as completed")
    }

    endLegacyBackgroundTask()
  }

  /// 取消后台任务请求
  func cancelRecognitionTask() {
    isRecognitionRunning = false
    BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.recognitionTaskIdentifier)
    endLegacyBackgroundTask()
    logger.info("[BackgroundTask] Cancelled recognition task request")
  }

  // MARK: - Task Handlers

  @available(iOS 26.0, *)
  private func handleContinuedProcessingTask(_ task: BGContinuedProcessingTask) {
    currentTask = task
    logger.info("[BackgroundTask] Handling BGContinuedProcessingTask")

    // 设置过期处理器
    task.expirationHandler = { [weak self] in
      logger.warning("[BackgroundTask] Task expiring, saving progress...")
      self?.expirationHandler?()
      self?.isRecognitionRunning = false
      task.setTaskCompleted(success: false)
    }

    // 注意：实际的识别工作已经在前台开始了
    // BGContinuedProcessingTask 只是告诉系统"我需要继续执行"
    // 识别逻辑在 PhotoDataManager.recognizeModelThing() 中
  }

  private func handleProcessingTask(_ task: BGProcessingTask) {
    currentTask = task
    logger.info("[BackgroundTask] Handling BGProcessingTask")

    task.expirationHandler = { [weak self] in
      logger.warning("[BackgroundTask] Processing task expiring...")
      self?.expirationHandler?()
      self?.isRecognitionRunning = false
      task.setTaskCompleted(success: false)
    }
  }

  // MARK: - Legacy Background Support (iOS < 26)

  private var legacyBackgroundTaskID: UIBackgroundTaskIdentifier = .invalid

  /// 请求传统后台执行时间 (约 30 秒，可能更长)
  private func requestLegacyBackgroundTime(expirationHandler: @escaping () -> Void) {
    legacyBackgroundTaskID = UIApplication.shared.beginBackgroundTask(
      withName: "PhotoRecognition"
    ) { [weak self] in
      logger.warning("[BackgroundTask] Legacy background time expiring...")
      expirationHandler()
      self?.endLegacyBackgroundTask()
    }

    if legacyBackgroundTaskID != .invalid {
      logger.info("[BackgroundTask] Started legacy background task")
    }
  }

  /// 结束传统后台任务
  func endLegacyBackgroundTask() {
    if legacyBackgroundTaskID != .invalid {
      UIApplication.shared.endBackgroundTask(legacyBackgroundTaskID)
      legacyBackgroundTaskID = .invalid
      logger.info("[BackgroundTask] Ended legacy background task")
    }
  }
}

// MARK: - Scene Lifecycle Integration

extension BackgroundTaskManager {

  /// 当 app 进入后台时调用
  func handleSceneDidEnterBackground() {
    guard isRecognitionRunning else { return }
    logger.info("[BackgroundTask] Scene entered background while recognition running")
    // BGContinuedProcessingTask 会自动接管
  }

  /// 当 app 回到前台时调用
  func handleSceneWillEnterForeground() {
    logger.info("[BackgroundTask] Scene will enter foreground")
    // 可以在这里恢复 UI 更新
  }
}
