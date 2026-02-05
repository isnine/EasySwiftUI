//
//  PhotoPermissionManager.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/30.
//

import Photos
import SwiftUI

/// Centralized manager for photo library authorization and change observation
/// All views that need photo access should observe this manager for permission changes
@Observable
final class PhotoPermissionManager: NSObject, PHPhotoLibraryChangeObserver {
    /// Shared singleton instance
    static let shared = PhotoPermissionManager()
    
    /// Current authorization status
    private(set) var authorizationStatus: PHAuthorizationStatus = .notDetermined
    
    /// Notification fired when photo library changes occur (including permission changes)
    static let photoLibraryDidChangeNotification = Notification.Name("PhotoPermissionManager.photoLibraryDidChange")
    
    private override init() {
        super.init()
        checkAuthorizationStatus()
        registerForChanges()
    }
    
    deinit {
        PHPhotoLibrary.shared().unregisterChangeObserver(self)
    }
    
    // MARK: - Authorization
    
    /// Check and update current authorization status
    func checkAuthorizationStatus() {
        let newStatus = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        if newStatus != authorizationStatus {
            authorizationStatus = newStatus
            notifyPermissionChange()
        }
    }
    
    /// Request photo library access
    @MainActor
    func requestAuthorization() async {
        let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        authorizationStatus = status
        notifyPermissionChange()
    }
    
    /// Returns true if we have full or limited access
    var hasAccess: Bool {
        authorizationStatus == .authorized || authorizationStatus == .limited
    }
    
    // MARK: - Change Observation
    
    private func registerForChanges() {
        PHPhotoLibrary.shared().register(self)
    }
    
    /// PHPhotoLibraryChangeObserver - called when photo library changes
    func photoLibraryDidChange(_ changeInstance: PHChange) {
        Task { @MainActor in
            // Recheck authorization status in case it changed
            checkAuthorizationStatus()
            
            // Post notification for any observers that need to reload data
            NotificationCenter.default.post(
                name: Self.photoLibraryDidChangeNotification,
                object: self,
                userInfo: ["change": changeInstance]
            )
        }
    }
    
    /// Notify all observers about permission change
    private func notifyPermissionChange() {
        NotificationCenter.default.post(
            name: Self.photoLibraryDidChangeNotification,
            object: self,
            userInfo: nil
        )
    }
}

// MARK: - Scene Phase Permission Checker

/// A view modifier that checks photo permission when app becomes active
/// This handles the case when user grants permission in Settings app
struct PhotoPermissionChecker: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase
    
    func body(content: Content) -> some View {
        content
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active {
                    PhotoPermissionManager.shared.checkAuthorizationStatus()
                }
            }
    }
}

extension View {
    /// Add photo permission checking when app becomes active
    func checkPhotoPermissionOnActive() -> some View {
        modifier(PhotoPermissionChecker())
    }
}
