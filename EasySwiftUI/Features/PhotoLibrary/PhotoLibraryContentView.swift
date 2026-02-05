//
//  PhotoLibraryContentView.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/28.
//

import Photos
import SwiftUI

/// Photo library content view for use within TabView
struct PhotoLibraryContentView: View {
    @State private var photoService = PhotoLibraryService()
    @Binding var isSelectionMode: Bool
    @State private var selectedItems: Set<String> = []
    
    /// Track permission manager for UI updates
    private var permissionManager: PhotoPermissionManager { PhotoPermissionManager.shared }
    
    var body: some View {
        NavigationStack {
            Group {
                switch permissionManager.authorizationStatus {
                case .authorized, .limited:
                    photoGridContent
                case .notDetermined:
                    requestAccessView
                case .denied, .restricted:
                    deniedAccessView
                @unknown default:
                    requestAccessView
                }
            }
            .navigationTitle("Library")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    toolbarContent
                }
            }
            .toolbar(isSelectionMode ? .hidden : .visible, for: .tabBar)
            .animation(.easeInOut(duration: 0.25), value: isSelectionMode)
        }
        .checkPhotoPermissionOnActive()
        .onReceive(NotificationCenter.default.publisher(for: PhotoPermissionManager.photoLibraryDidChangeNotification)) { _ in
            // Reload photos when permission changes or library updates
            if permissionManager.hasAccess && photoService.photoItems.isEmpty {
                photoService.fetchAllPhotos()
            }
        }
    }
    
    // MARK: - Subviews
    
    private var photoGridContent: some View {
        PhotoGridView(
            photoItems: photoService.photoItems,
            photoService: photoService,
            isSelectionMode: isSelectionMode,
            selectedItems: $selectedItems
        )
        .overlay {
            if photoService.isLoading {
                ProgressView()
                    .scaleEffect(1.5)
            } else if photoService.photoItems.isEmpty {
                ContentUnavailableView(
                    "No Photos",
                    systemImage: "photo.on.rectangle.angled",
                    description: Text("No photos in your library yet")
                )
            }
        }
        .safeAreaInset(edge: .bottom) {
            // Bottom toolbar in selection mode - above TabBar
            if isSelectionMode {
                bottomToolbar
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: isSelectionMode)
        .onAppear {
            // Always try to load photos when view appears
            if photoService.photoItems.isEmpty && !photoService.isLoading {
                photoService.fetchAllPhotos()
            }
        }
    }
    
    private var requestAccessView: some View {
        ContentUnavailableView {
            Label("Photo Access Required", systemImage: "photo.badge.plus")
        } description: {
            Text("Please grant access to your photo library to view and manage photos")
        } actions: {
            Button("Allow Access") {
                Task {
                    await photoService.requestAuthorization()
                }
            }
            .buttonStyle(.glassProminent)
        }
    }
    
    private var deniedAccessView: some View {
        ContentUnavailableView {
            Label("Cannot Access Photos", systemImage: "exclamationmark.triangle")
        } description: {
            Text("Please allow photo library access in Settings")
        } actions: {
            Button("Open Settings") {
                if let settingsURL = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(settingsURL)
                }
            }
            .buttonStyle(.glass)
        }
    }
    
    private var filterButton: some View {
        Button {
            // Filter action
        } label: {
            Image(systemName: "line.3.horizontal.decrease")
        }
    }
    
    private var moreButton: some View {
        Button {
            // More actions
        } label: {
            Image(systemName: "ellipsis")
        }
    }
    
    private var closeButton: some View {
        Button {
            withAnimation {
                isSelectionMode = false
                selectedItems.removeAll()
            }
        } label: {
            Image(systemName: "xmark")
        }
    }
    
    // MARK: - Toolbar Content Views
    
    @ViewBuilder
    private var toolbarContent: some View {
        if isSelectionMode {
            // Selection mode: filter + more + close buttons in a group
            HStack(spacing: 12) {
                filterButton
                moreButton
                closeButton
            }
        } else {
            // Normal mode: filter + select
            HStack(spacing: 12) {
                filterButton
                
                Button {
                    withAnimation {
                        isSelectionMode = true
                    }
                } label: {
                    Text("Select")
                }
            }
        }
    }
    
    // MARK: - Bottom Toolbar
    
    private var bottomToolbar: some View {
        HStack {
            // Share button
            Button {
                // Share action
            } label: {
                Image(systemName: "square.and.arrow.up")
                    .frame(width: 44, height: 44)
            }
            .disabled(selectedItems.isEmpty)
            
            Spacer()
            
            // Selection status text
            Text(selectedItems.isEmpty ? "Select items" : "\(selectedItems.count) selected")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            
            Spacer()
            
            // Delete button
            Button(role: .destructive) {
                // Delete action
            } label: {
                Image(systemName: "trash")
                    .frame(width: 44, height: 44)
            }
            .disabled(selectedItems.isEmpty)
        }
        .padding(.horizontal, 20)
        .frame(height: 60)
        .glassEffect(.regular, in: .capsule)
        .padding(.horizontal, 16)
    }
}

#Preview {
    PhotoLibraryContentView(isSelectionMode: .constant(false))
}
