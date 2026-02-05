//
//  PhotoToolbar.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/29.
//

import SwiftUI

/// Bottom toolbar for photo detail actions with Liquid Glass style
struct PhotoToolbar: View {
    let isFavorite: Bool
    var onShare: () -> Void
    var onFavorite: () -> Void
    var onInfo: () -> Void
    var onDelete: () -> Void
    
    var body: some View {
        HStack(spacing: 0) {
            // Share button (standalone)
            Button(action: onShare) {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 20))
                    .foregroundStyle(.primary)
                    .frame(width: 56, height: 56)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: .circle)
            
            Spacer()
            
            // Center button group
            HStack(spacing: 0) {
                ToolbarButton(
                    icon: isFavorite ? "heart.fill" : "heart",
                    action: onFavorite
                )
                .foregroundStyle(isFavorite ? .red : .primary)
                
                ToolbarButton(icon: "info.circle", action: onInfo)
            }
            .glassEffect(.regular.interactive(), in: .capsule)
            
            Spacer()
            
            // Delete button (standalone)
            Button(action: onDelete) {
                Image(systemName: "trash")
                    .font(.system(size: 20))
                    .foregroundStyle(.primary)
                    .frame(width: 56, height: 56)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: .circle)
        }
        .padding(.horizontal, 20)
    }
}

/// Individual toolbar button
private struct ToolbarButton: View {
    let icon: String
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 20))
                .frame(width: 56, height: 56)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        
        VStack {
            Spacer()
            PhotoToolbar(
                isFavorite: false,
                onShare: {},
                onFavorite: {},
                onInfo: {},
                onDelete: {}
            )
        }
        .padding(.bottom, 20)
    }
}
