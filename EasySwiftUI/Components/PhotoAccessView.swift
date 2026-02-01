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
            Label("Photo Access Required", systemImage: "photo.badge.plus")
        } description: {
            Text("Please grant access to your photo library to view and manage photos")
        } actions: {
            Button("Allow Access") {
                Task {
                    await onRequestAccess()
                }
            }
            .buttonStyle(.glassProminent)
        }
    }
    
    private var deniedAccessView: some View {
        ContentUnavailableView {
            Label("Cannot Access Photos", systemImage: "exclamationmark.triangle")
        } description: {
            Text("Please allow photo library access in Settings")
        } actions: {
            Button("Open Settings") {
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
            "No Albums",
            systemImage: "rectangle.stack.badge.plus",
            description: Text("No albums in your photo library yet")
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
