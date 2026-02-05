//
//  PhotoDetailView.swift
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

/// Full-screen photo detail view with Liquid Glass UI
struct PhotoDetailView: View {
    @Environment(\.dismiss) private var dismiss
    
    @State private var viewModel: PhotoDetailViewModel
    @State private var showInfoSheet = false
    @State private var shareItem: ShareItem?
    
    init(photoItems: [PhotoItem], initialIndex: Int) {
        _viewModel = State(initialValue: PhotoDetailViewModel(
            photoItems: photoItems,
            initialIndex: initialIndex
        ))
    }
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Background - adapts to system appearance
                Color.platformSystemBackground.ignoresSafeArea()
                
                // Main content
                VStack(spacing: 0) {
                    // Navigation bar
                    if viewModel.showControls {
                        PhotoDetailNavBar(
                            formattedDate: viewModel.formattedDate,
                            formattedTime: viewModel.formattedTime,
                            containsPeople: viewModel.currentPhoto?.containsPeople ?? false,
                            onBack: { dismiss() }
                        )
                        .padding(.top, 8)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                        .zIndex(1) // Ensure nav bar is above TabView for gesture priority
                    }
                    
                    Spacer()
                    
                    // Photo viewer with paging
                    TabView(selection: Binding(
                        get: { viewModel.currentIndex },
                        set: { viewModel.goToPhoto(at: $0) }
                    )) {
                        ForEach(Array(viewModel.photos.enumerated()), id: \.element.id) { index, photo in
                            PhotoPageView(
                                photo: photo,
                                viewModel: viewModel,
                                isCurrentPage: index == viewModel.currentIndex,
                                onTap: { viewModel.toggleControls() }
                            )
                            .tag(index)
                        }
                    }
                    #if os(iOS)
                    .tabViewStyle(.page(indexDisplayMode: .never))
                    #endif
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    
                    Spacer()
                    
                    // Bottom controls
                    if viewModel.showControls {
                        VStack(spacing: 16) {
                            // Thumbnail scrubber
                            ThumbnailScrubber(
                                photos: viewModel.photos,
                                selectedIndex: Binding(
                                    get: { viewModel.currentIndex },
                                    set: { viewModel.goToPhoto(at: $0) }
                                ),
                                onLoadThumbnail: { photo, size in
                                    await viewModel.loadThumbnail(for: photo, size: size)
                                }
                            )
                            
                            // Toolbar
                            PhotoToolbar(
                                isFavorite: viewModel.currentPhoto?.isFavorite ?? false,
                                onShare: {
                                    Task {
                                        if let image = await viewModel.getImageForSharing() {
                                            shareItem = ShareItem(image: image)
                                        }
                                    }
                                },
                                onFavorite: { Task { await viewModel.toggleFavorite() } },
                                onInfo: { showInfoSheet = true },
                                onDelete: {
                                    Task {
                                        let shouldDismiss = await viewModel.deletePhoto()
                                        if shouldDismiss {
                                            dismiss()
                                        }
                                    }
                                }
                            )
                        }
                        .padding(.bottom, 20)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }
                }
            }
            .animation(.easeInOut(duration: 0.2), value: viewModel.showControls)
        }
        #if os(iOS)
        .navigationBarHidden(true)
        .statusBarHidden(!viewModel.showControls)
        #else
        .toolbar(.hidden)
        #endif
        .sheet(isPresented: $showInfoSheet) {
            PhotoInfoSheet(photo: viewModel.currentPhoto)
                .presentationDetents([.medium, .large])
        }
        .sheet(item: $shareItem) { item in
            ShareSheet(items: [item.image])
        }
    }
}

/// Individual photo page in the paging view
private struct PhotoPageView: View {
    let photo: PhotoDetail
    let viewModel: PhotoDetailViewModel
    let isCurrentPage: Bool
    var onTap: () -> Void
    
    @State private var image: PlatformImage?
    @State private var isLoading = true
    
    var body: some View {
        ZStack {
            if let image {
                ZoomableImageView(image: image, onTap: onTap)
            } else {
                ProgressView()
                    .tint(.primary)
            }
        }
        .task {
            isLoading = true
            let size = CGSize(
                width: CGFloat(photo.pixelWidth),
                height: CGFloat(photo.pixelHeight)
            )
            image = await viewModel.loadThumbnail(for: photo, size: size)
            isLoading = false
            
            // Cache image in ViewModel for sharing if this is current page
            if isCurrentPage {
                viewModel.setCurrentDisplayedImage(image)
            }
        }
        .onChange(of: isCurrentPage) { _, isCurrent in
            // Update cached image when this page becomes current
            if isCurrent {
                viewModel.setCurrentDisplayedImage(image)
            }
        }
    }
}

/// Sheet showing photo metadata
private struct PhotoInfoSheet: View {
    let photo: PhotoDetail?
    
    var body: some View {
        NavigationStack {
            List {
                if let photo {
                    Section("Details") {
                        LabeledContent("Date") {
                            if let date = photo.creationDate {
                                Text(date, style: .date)
                            }
                        }
                        LabeledContent("Time") {
                            if let date = photo.creationDate {
                                Text(date, style: .time)
                            }
                        }
                        LabeledContent("Dimensions") {
                            Text("\(photo.pixelWidth) x \(photo.pixelHeight)")
                        }
                    }
                    
                    if let location = photo.location {
                        Section("Location") {
                            LabeledContent("Latitude") {
                                Text(String(format: "%.6f", location.coordinate.latitude))
                            }
                            LabeledContent("Longitude") {
                                Text(String(format: "%.6f", location.coordinate.longitude))
                            }
                        }
                    }
                }
            }
            .navigationTitle("Photo Info")
            .navigationBarTitleDisplayModeInline()
        }
    }
}

/// Wrapper to make PlatformImage identifiable for sheet(item:) presentation
private struct ShareItem: Identifiable {
    let id = UUID()
    let image: PlatformImage
}

#if canImport(UIKit)
/// A SwiftUI wrapper for UIActivityViewController to enable system sharing
private struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
#elseif canImport(AppKit)
/// A SwiftUI wrapper for NSSharingServicePicker to enable system sharing on macOS
private struct ShareSheet: View {
    let items: [Any]
    
    var body: some View {
        // On macOS, we typically use NSSharingServicePicker differently
        // For now, provide a simple placeholder
        Text("Sharing not available on macOS")
    }
}
#endif

#Preview {
    PhotoDetailView(photoItems: [], initialIndex: 0)
}
