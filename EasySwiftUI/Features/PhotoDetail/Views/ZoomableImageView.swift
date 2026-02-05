//
//  ZoomableImageView.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/29.
//

import SwiftUI

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// A view that displays an image with zoom and pan gestures
/// Only enables drag gesture when zoomed in, allowing TabView swipe when at 1x scale
struct ZoomableImageView: View {
    let image: PlatformImage
    var onTap: (() -> Void)?
    
    @State private var scale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero
    
    private let minScale: CGFloat = 1.0
    private let maxScale: CGFloat = 5.0
    
    /// Whether the image is zoomed in (scale > 1)
    private var isZoomed: Bool {
        scale > 1.01 // Small threshold to avoid floating point issues
    }
    
    var body: some View {
        GeometryReader { geometry in
            Image(platformImage: image)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .scaleEffect(scale)
                .offset(offset)
                .frame(width: geometry.size.width, height: geometry.size.height)
                .contentShape(Rectangle())
                .onTapGesture(count: 2) {
                    handleDoubleTap()
                }
                .onTapGesture(count: 1) {
                    onTap?()
                }
                .gesture(magnifyGesture)
                .gesture(isZoomed ? dragGesture(in: geometry) : nil)
                .animation(.interactiveSpring(), value: scale)
                .animation(.interactiveSpring(), value: offset)
        }
    }
    
    // MARK: - Gesture Handlers
    
    private func handleDoubleTap() {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            if scale > 1.0 {
                // Reset to original size
                scale = 1.0
                offset = .zero
            } else {
                // Zoom to 2x
                scale = 2.0
            }
            lastScale = scale
            lastOffset = offset
        }
    }
    
    private var magnifyGesture: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                let newScale = lastScale * value.magnification
                scale = min(max(newScale, minScale), maxScale)
            }
            .onEnded { _ in
                lastScale = scale
                if scale <= minScale {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        scale = 1.0
                        offset = .zero
                        lastOffset = .zero
                        lastScale = 1.0
                    }
                }
            }
    }
    
    private func dragGesture(in geometry: GeometryProxy) -> some Gesture {
        DragGesture(minimumDistance: 5)
            .onChanged { value in
                let newOffset = CGSize(
                    width: lastOffset.width + value.translation.width,
                    height: lastOffset.height + value.translation.height
                )
                
                // Calculate bounds
                let maxOffsetX = (geometry.size.width * (scale - 1)) / 2
                let maxOffsetY = (geometry.size.height * (scale - 1)) / 2
                
                offset = CGSize(
                    width: min(max(newOffset.width, -maxOffsetX), maxOffsetX),
                    height: min(max(newOffset.height, -maxOffsetY), maxOffsetY)
                )
            }
            .onEnded { _ in
                lastOffset = offset
            }
    }
}

#Preview {
    #if canImport(UIKit)
    ZoomableImageView(image: UIImage(systemName: "photo")!)
    #elseif canImport(AppKit)
    ZoomableImageView(image: NSImage(systemSymbolName: "photo", accessibilityDescription: nil)!)
    #endif
}
