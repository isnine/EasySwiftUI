//
//  PhotoAccessView.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/29.
//

import Photos
import SwiftUI

/// Reusable view for handling photo library access states
struct PhotoAccessView: View {
    let authorizationStatus: PHAuthorizationStatus
    let onRequestAccess: () async -> Void
    
    var body: some View {
        switch authorizationStatus {
        case .notDetermined:
            requestAccessView
        case .denied, .restricted:
            deniedAccessView
        default:
            // For authorized/limited, this view shouldn't be shown
            EmptyView()
        }
    }
    
    // MARK: - Subviews
    
    private var requestAccessView: some View {
        ContentUnavailableView {
            Label("需要访问照片", systemImage: "photo.badge.plus")
        } description: {
            Text("请授权访问您的照片库以查看和管理照片")
        } actions: {
            Button("允许访问") {
                Task {
                    await onRequestAccess()
                }
            }
            .buttonStyle(.glassProminent)
        }
    }
    
    private var deniedAccessView: some View {
        ContentUnavailableView {
            Label("无法访问照片", systemImage: "exclamationmark.triangle")
        } description: {
            Text("请在设置中允许访问照片库")
        } actions: {
            Button("打开设置") {
                if let settingsURL = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(settingsURL)
                }
            }
            .buttonStyle(.glass)
        }
    }
}

/// Empty state view when no albums are available
struct EmptyAlbumsView: View {
    var body: some View {
        ContentUnavailableView(
            "没有相册",
            systemImage: "rectangle.stack.badge.plus",
            description: Text("您的照片库中还没有相册")
        )
    }
}

#Preview("Request Access") {
    PhotoAccessView(authorizationStatus: .notDetermined) {
        print("Request access")
    }
}

#Preview("Denied") {
    PhotoAccessView(authorizationStatus: .denied) {
        print("Request access")
    }
}

#Preview("Empty Albums") {
    EmptyAlbumsView()
}
