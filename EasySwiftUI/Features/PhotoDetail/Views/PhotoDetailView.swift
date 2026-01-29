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
#endif

/// Full-screen photo detail view with Liquid Glass UI
struct PhotoDetailView: View {
    @Environment(\.dismiss) private var dismiss
    
    @State private var viewModel: PhotoDetailViewModel
    @State private var showShareSheet = false
    @State private var showInfoSheet = false
    
    init(photoItems: [PhotoItem], initialIndex: Int) {
        _viewModel = State(initialValue: PhotoDetailViewModel(
            photoItems: photoItems,
            initialIndex: initialIndex
        ))
    }
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Background
                Color.black.ignoresSafeArea()
                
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
                                onTap: { viewModel.toggleControls() }
                            )
                            .tag(index)
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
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
                                onShare: { showShareSheet = true },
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
        .navigationBarHidden(true)
        .statusBarHidden(!viewModel.showControls)
        .sheet(isPresented: $showInfoSheet) {
            PhotoInfoSheet(photo: viewModel.currentPhoto)
                .presentationDetents([.medium, .large])
        }
    }
}

/// Individual photo page in the paging view
private struct PhotoPageView: View {
    let photo: PhotoDetail
    let viewModel: PhotoDetailViewModel
    var onTap: () -> Void
    
    @State private var image: UIImage?
    @State private var isLoading = true
    
    var body: some View {
        ZStack {
            if let image {
                ZoomableImageView(image: image, onTap: onTap)
            } else {
                ProgressView()
                    .tint(.white)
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
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

#Preview {
    PhotoDetailView(photoItems: [], initialIndex: 0)
}
