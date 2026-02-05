//
//  PhotoDetailNavBar.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/29.
//

import SwiftUI

/// Navigation bar for photo detail view with Liquid Glass style
struct PhotoDetailNavBar: View {
    let formattedDate: String
    let formattedTime: String
    let containsPeople: Bool
    var onBack: () -> Void
    
    var body: some View {
        HStack {
            // Back button
            Button(action: onBack) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: .circle)
            
            Spacer()
            
            // Date and time label
            VStack(spacing: 2) {
                Text(formattedDate)
                    .font(.subheadline)
                    .fontWeight(.medium)
                HStack(spacing: 4) {
                    Text(formattedTime)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if containsPeople {
                        Image(systemName: "person.2.fill")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .glassEffect(.regular, in: .capsule)
            
            Spacer()
            
            // Spacer to balance the back button
            Color.clear
                .frame(width: 44, height: 44)
        }
        .padding(.horizontal, 16)
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        
        VStack {
            PhotoDetailNavBar(
                formattedDate: "Dec 24, 2025",
                formattedTime: "18:34",
                containsPeople: true,
                onBack: {}
            )
            Spacer()
        }
    }
}
