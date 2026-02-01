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

/// Reusable empty state view for album lists
/// Supports customizable title, icon, and description
struct EmptyAlbumsView: View {
    let title: String
    let systemImage: String
    let description: String?
    
    /// Default initializer with customizable parameters
    init(
        title: String = "No Albums",
        systemImage: String = "photo.on.rectangle.angled",
        description: String? = nil
    ) {
        self.title = title
        self.systemImage = systemImage
        self.description = description
    }
    
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: systemImage)
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            
            if let description {
                Text(description)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Convenience Extensions for EmptyAlbumsView

extension EmptyAlbumsView {
    /// Empty state for Category albums
    static func category(hasScannedBefore: Bool) -> EmptyAlbumsView {
        EmptyAlbumsView(
            title: "No albums",
            systemImage: "photo.on.rectangle.angled",
            description: hasScannedBefore ? nil : "Tap \"Start Scan\" to recognize photos"
        )
    }
    
    /// Empty state for Things albums
    static func things(hasScannedBefore: Bool) -> EmptyAlbumsView {
        EmptyAlbumsView(
            title: "No albums",
            systemImage: "photo.on.rectangle.angled",
            description: hasScannedBefore ? nil : "Tap \"Start Scan\" to recognize photos"
        )
    }
    
    /// Empty state for Types albums
    static var types: EmptyAlbumsView {
        EmptyAlbumsView(
            title: "No type albums",
            systemImage: "photo.badge.checkmark",
            description: "System smart albums will appear here"
        )
    }
    
    /// Empty state for Location albums
    static func location(hasLocationScanned: Bool) -> EmptyAlbumsView {
        EmptyAlbumsView(
            title: "No location albums",
            systemImage: "mappin.slash",
            description: hasLocationScanned
                ? "Photos with location data will appear here"
                : "Tap \"Start Location Scan\" to organize by location"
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

#Preview("Empty Albums - Default") {
    EmptyAlbumsView()
}

#Preview("Empty Albums - Category") {
    EmptyAlbumsView.category(hasScannedBefore: false)
}

#Preview("Empty Albums - Types") {
    EmptyAlbumsView.types
}

#Preview("Empty Albums - Location") {
    EmptyAlbumsView.location(hasLocationScanned: true)
}
