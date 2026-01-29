//
//  SmartAlbumCategoryPicker.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/29.
//

import SwiftUI

/// Categories for smart album filtering
enum SmartAlbumCategory: String, CaseIterable, Identifiable {
    case category = "类别"
    case things = "事物"
    case places = "地点"
    case types = "类型"
    
    var id: String { rawValue }
}

/// Bottom accessory view for smart album category selection
/// Adapts layout based on TabViewBottomAccessoryPlacement (expanded vs inline)
struct SmartAlbumCategoryPicker: View {
    @Binding var selectedCategory: SmartAlbumCategory
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement
    
    var body: some View {
        HStack(spacing: placement == .inline ? 16 : 24) {
            ForEach(SmartAlbumCategory.allCases) { category in
                CategoryTab(
                    title: category.rawValue,
                    isSelected: selectedCategory == category,
                    placement: placement
                ) {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        selectedCategory = category
                    }
                }
            }
            
            if placement == .expanded {
                Spacer()
            }
        }
        .padding(.horizontal, placement == .inline ? 8 : 16)
        .frame(maxWidth: .infinity, alignment: placement == .inline ? .center : .leading)
    }
}

/// Individual category tab button
private struct CategoryTab: View {
    let title: String
    let isSelected: Bool
    let placement: TabViewBottomAccessoryPlacement?
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Text(title)
                    .font(placement == .inline ? .caption : .subheadline)
                    .fontWeight(isSelected ? .semibold : .regular)
                    .foregroundStyle(isSelected ? .primary : .secondary)
                
                // Underline indicator
                if placement == .expanded {
                    Capsule()
                        .fill(isSelected ? Color.teal : Color.clear)
                        .frame(height: 2)
                        .frame(width: isSelected ? 24 : 0)
                }
            }
        }
        .buttonStyle(.plain)
        .animation(.easeInOut(duration: 0.2), value: isSelected)
    }
}

#Preview {
    @Previewable @State var selectedCategory: SmartAlbumCategory = .category
    
    VStack {
        Spacer()
        SmartAlbumCategoryPicker(selectedCategory: $selectedCategory)
            .padding()
            .background(.ultraThinMaterial)
    }
}
