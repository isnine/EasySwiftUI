//
//  AlbumCardView.swift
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

/// A reusable card view for displaying albums with cover image, title, and subtitle
struct AlbumCardView: View {
    let title: String
    let subtitle: String
    let coverImage: PlatformImage?
    var cornerRadius: CGFloat = 16
    
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            // Cover image
            coverImageView
            
            // Bottom gradient overlay
            LinearGradient(
                colors: [.clear, .black.opacity(0.6)],
                startPoint: .center,
                endPoint: .bottom
            )
            
            // Title and subtitle labels
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.white)
                
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.8))
            }
            .padding(12)
        }
        .aspectRatio(1, contentMode: .fill)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
    }
    
    // MARK: - Subviews
    
    @ViewBuilder
    private var coverImageView: some View {
        if let image = coverImage {
            Image(platformImage: image)
                .resizable()
                .aspectRatio(contentMode: .fill)
        } else {
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [.gray.opacity(0.3), .gray.opacity(0.5)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay {
                    Image(systemName: "photo.on.rectangle")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                }
        }
    }
}

#Preview {
    LazyVGrid(columns: [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ], spacing: 12) {
        AlbumCardView(title: "Landscape", subtitle: "4,119 photos", coverImage: nil)
        AlbumCardView(title: "People", subtitle: "2,847 photos", coverImage: nil)
    }
    .padding()
}
