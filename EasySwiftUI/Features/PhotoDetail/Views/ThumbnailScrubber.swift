//
//  ThumbnailScrubber.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/29.
//

import Photos
import SwiftUI

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Horizontal scrolling thumbnail strip for quick photo navigation
struct ThumbnailScrubber: View {
    let photos: [PhotoDetail]
    @Binding var selectedIndex: Int
    var onLoadThumbnail: (PhotoDetail, CGSize) async -> PlatformImage?
    
    private let thumbnailSize: CGFloat = 52
    private let spacing: CGFloat = 4
    
    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: spacing) {
                    ForEach(Array(photos.enumerated()), id: \.element.id) { index, photo in
                        ThumbnailItem(
                            photo: photo,
                            size: thumbnailSize,
                            isSelected: index == selectedIndex,
                            onLoadThumbnail: onLoadThumbnail
                        )
                        .id(index)
                        .onTapGesture {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                selectedIndex = index
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
            }
            .frame(height: thumbnailSize)
            .onChange(of: selectedIndex) { _, newValue in
                withAnimation(.easeInOut(duration: 0.2)) {
                    proxy.scrollTo(newValue, anchor: .center)
                }
            }
        }
    }
}

/// Individual thumbnail item in the scrubber
private struct ThumbnailItem: View {
    let photo: PhotoDetail
    let size: CGFloat
    let isSelected: Bool
    var onLoadThumbnail: (PhotoDetail, CGSize) async -> PlatformImage?
    
    @State private var thumbnailImage: PlatformImage?
    
    var body: some View {
        Group {
            if let image = thumbnailImage {
                Image(platformImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                Rectangle()
                    .fill(Color.gray.opacity(0.3))
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .overlay {
            if isSelected {
                RoundedRectangle(cornerRadius: 4)
                    .stroke(Color.primary, lineWidth: 2)
            }
        }
        .opacity(isSelected ? 1.0 : 0.6)
        .scaleEffect(isSelected ? 1.0 : 0.9)
        .task {
            let targetSize = CGSize(width: size * 2, height: size * 2)
            thumbnailImage = await onLoadThumbnail(photo, targetSize)
        }
    }
}

#Preview {
    @Previewable @State var selectedIndex = 0
    
    ZStack {
        Color.black.ignoresSafeArea()
        
        VStack {
            Spacer()
            ThumbnailScrubber(
                photos: [],
                selectedIndex: $selectedIndex,
                onLoadThumbnail: { _, _ in nil }
            )
        }
    }
}
