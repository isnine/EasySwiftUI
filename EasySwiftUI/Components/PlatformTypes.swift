//
//  PlatformTypes.swift
//  EasySwiftUI
//
//  Cross-platform type aliases and extensions for iOS/macOS compatibility
//

import SwiftUI

#if canImport(UIKit)
import UIKit
/// Platform-specific image type (UIImage on iOS, NSImage on macOS)
public typealias PlatformImage = UIImage
#elseif canImport(AppKit)
import AppKit
/// Platform-specific image type (UIImage on iOS, NSImage on macOS)
public typealias PlatformImage = NSImage
#endif

// MARK: - SwiftUI Image Extension

extension Image {
    /// Creates an Image from a platform-specific image type
    init(platformImage: PlatformImage) {
        #if canImport(UIKit)
        self.init(uiImage: platformImage)
        #elseif canImport(AppKit)
        self.init(nsImage: platformImage)
        #endif
    }
}

// MARK: - CIImage Extension

extension CIImage {
    /// Creates a CIImage from a platform-specific image type
    convenience init?(platformImage: PlatformImage) {
        #if canImport(UIKit)
        self.init(image: platformImage)
        #elseif canImport(AppKit)
        guard let cgImage = platformImage.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return nil
        }
        self.init(cgImage: cgImage)
        #endif
    }
}

// MARK: - Cross-Platform Colors

/// Cross-platform color helpers for semantic system colors
extension Color {
    /// System background color (adapts to light/dark mode)
    static var platformSystemBackground: Color {
        #if canImport(UIKit)
        Color(.systemBackground)
        #else
        Color(nsColor: .windowBackgroundColor)
        #endif
    }
    
    /// System grouped background color
    static var platformSystemGroupedBackground: Color {
        #if canImport(UIKit)
        Color(.systemGroupedBackground)
        #else
        Color(nsColor: .windowBackgroundColor)
        #endif
    }
    
    /// Secondary system grouped background color
    static var platformSecondarySystemGroupedBackground: Color {
        #if canImport(UIKit)
        Color(.secondarySystemGroupedBackground)
        #else
        Color(nsColor: .controlBackgroundColor)
        #endif
    }
}

// MARK: - Cross-Platform View Modifiers

extension View {
    /// Applies navigationBarTitleDisplayMode on iOS, no-op on macOS
    @ViewBuilder
    func navigationBarTitleDisplayModeInline() -> some View {
        #if os(iOS)
        self.navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }
    
    /// Applies navigationBarTitleDisplayMode(.large) on iOS, no-op on macOS
    @ViewBuilder
    func navigationBarTitleDisplayModeLarge() -> some View {
        #if os(iOS)
        self.navigationBarTitleDisplayMode(.large)
        #else
        self
        #endif
    }
    
    /// Applies fullScreenCover on iOS, sheet on macOS
    @ViewBuilder
    func fullScreenCoverOrSheet<Item: Identifiable, Content: View>(
        item: Binding<Item?>,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping (Item) -> Content
    ) -> some View {
        #if os(iOS)
        self.fullScreenCover(item: item, onDismiss: onDismiss, content: content)
        #else
        self.sheet(item: item, onDismiss: onDismiss, content: content)
        #endif
    }
    
    /// Applies toolbar visibility for tabBar on iOS, no-op on macOS
    @ViewBuilder
    func toolbarVisibilityForTabBar(_ visibility: Visibility) -> some View {
        #if os(iOS)
        self.toolbar(visibility, for: .tabBar)
        #else
        self
        #endif
    }
}

// MARK: - Cross-Platform URL Helpers

/// Opens system settings URL on iOS, System Preferences on macOS
func openSystemSettings() {
    #if canImport(UIKit)
    if let settingsURL = URL(string: UIApplication.openSettingsURLString) {
        UIApplication.shared.open(settingsURL)
    }
    #elseif canImport(AppKit)
    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Photos") {
        NSWorkspace.shared.open(url)
    }
    #endif
}

// MARK: - Cross-Platform Toolbar Placement

extension ToolbarItemPlacement {
    /// Top bar trailing on iOS, automatic on macOS
    static var platformTopBarTrailing: ToolbarItemPlacement {
        #if os(iOS)
        .topBarTrailing
        #else
        .automatic
        #endif
    }
}
