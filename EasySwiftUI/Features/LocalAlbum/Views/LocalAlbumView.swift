//
//  LocalAlbumView.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/29.
//

import Photos
import SwiftUI

/// Main view displaying local user albums in a 2-column grid layout
struct LocalAlbumView: View {
    @State private var albumService = LocalAlbumService()
    
    /// Track permission manager for UI updates
    private var permissionManager: PhotoPermissionManager { PhotoPermissionManager.shared }
    
    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]
    
    var body: some View {
        NavigationStack {
            contentView
                .navigationTitle("Local")
                .background(Color.platformSystemGroupedBackground)
                .onAppear {
                    if permissionManager.hasAccess {
                        if albumService.albums.isEmpty && !albumService.isLoading {
                            albumService.fetchAlbums()
                        }
                    }
                }
        }
        .checkPhotoPermissionOnActive()
        .onReceive(NotificationCenter.default.publisher(for: PhotoPermissionManager.photoLibraryDidChangeNotification)) { _ in
            // Reload albums when permission changes or library updates
            if permissionManager.hasAccess && albumService.albums.isEmpty {
                albumService.fetchAlbums()
            }
        }
    }
    
    @ViewBuilder
    private var contentView: some View {
        switch permissionManager.authorizationStatus {
        case .authorized, .limited:
            albumContent
        case .notDetermined:
            PhotoAccessView(authorizationStatus: .notDetermined) {
                await albumService.requestAuthorization()
            }
        case .denied, .restricted:
            PhotoAccessView(authorizationStatus: permissionManager.authorizationStatus) {
                await albumService.requestAuthorization()
            }
        @unknown default:
            PhotoAccessView(authorizationStatus: .notDetermined) {
                await albumService.requestAuthorization()
            }
        }
    }
    
    // MARK: - Subviews
    
    private var albumContent: some View {
        ScrollView {
            if albumService.isLoading {
                ProgressView()
                    .scaleEffect(1.5)
                    .frame(maxWidth: .infinity, minHeight: 300)
            } else if albumService.albums.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "rectangle.stack.badge.plus")
                        .font(.system(size: 60))
                        .foregroundStyle(.secondary)
                    Text("No Albums")
                        .font(.title2)
                        .fontWeight(.semibold)
                    Text("No albums in your photo library yet")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 300)
            } else {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(albumService.albums) { album in
                        NavigationLink(destination: AlbumPhotoListView(
                            title: album.title,
                            assetCollection: album.assetCollection
                        )) {
                            AlbumCardView(
                                title: album.title,
                                subtitle: "\(album.photoCount) photos",
                                coverImage: albumService.coverImages[album.id]
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
            }
        }
    }
}

#Preview {
    LocalAlbumView()
}
