//
//  MySystemView.swift
//  easy
//
//  Created by Zander Wang on 2026/01/30.
//

import Combine
import Photos
import SwiftUI

// MARK: - MySystemView

struct MySystemView: View {

    // MARK: - Properties

    let photoDataManager: PhotoDataManager

    @State private var albums: [Album] = []
    @State private var cancellables = Set<AnyCancellable>()

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
    ]

    // MARK: - Body

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 12.fit) {
                ForEach(albums, id: \.key) { album in
                    if album.name == "kCreateAlbum" {
                        NewAlbumCardView {
                            presentNewAlbumAlert()
                        }
                    }
                    else {
                        NavigationLink {
                            AlbumPhotoListView(album: album)
                        }
                        label: {
                            AlbumSearchCellView(album: album)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 22.fit)
            .padding(.top, 22.fit)
            .padding(.bottom, 100)
        }
        .background(Color.white)
        .navigationTitle(NSLocalizedString("System Albums", comment: "System albums screen title"))
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    SettingView()
                }
                label: {
                    Image("nav_item_set")
                        .renderingMode(.template)
                        .foregroundColor(.black)
                }
            }
        }
        .onAppear {
            reloadData()
            subscribeToAlbumChanges()
        }
    }
}

// MARK: - Private Methods

private extension MySystemView {
    func reloadData() {
        var newAlbums = PhotoDataManager.shared.systemDictionary.map { $0.value }

        if PHPhotoLibrary.hasAccess {
            newAlbums.append(Album(photos: nil, name: "kCreateAlbum", type: .local))
        }

        albums = newAlbums
    }

    func subscribeToAlbumChanges() {
        NotificationCenter.default.publisher(for: .albumChanged)
            .merge(with: NotificationCenter.default.publisher(for: .localAlbumsLoaded))
            .receive(on: DispatchQueue.main)
            .sink { _ in
                reloadData()
            }
            .store(in: &cancellables)
    }

    func presentNewAlbumAlert() {
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let rootVC = windowScene.windows.first?.rootViewController
        else {
            return
        }

        let alert = AlbumHelper.showNewLocalAlert { nameStr in
            DispatchQueue.ensureInMainThread {
                NoticeHelper.shake(style: .light)
                if nameStr != nil {
                    NoticeHelper.showSuccess(NSLocalizedString("new_success", comment: ""))
                }
                else {
                    NoticeHelper.showError(NSLocalizedString("new_failure", comment: ""))
                }
            }
        }

        var topVC = rootVC
        while let presented = topVC.presentedViewController {
            topVC = presented
        }
        topVC.present(alert, animated: true)
    }
}

// MARK: - NewAlbumCardView

private struct NewAlbumCardView: View {

    let action: () -> Void

    private let cellSize: CGFloat = 179.0.fit

    var body: some View {
        Button(action: action) {
            VStack {
                Image(systemName: "plus")
                    .font(.system(size: 40, weight: .light))
                    .foregroundColor(Color(hex: "#808A8A"))

                Text(NSLocalizedString("New Album", comment: "Create new album button"))
                    .font(.custom("PingFangSC-Light", size: 15))
                    .foregroundColor(Color(hex: "#808A8A"))
            }
            .frame(width: cellSize, height: cellSize)
            .background(Color(red: 246 / 255, green: 246 / 255, blue: 246 / 255))
            .clipShape(RoundedRectangle(cornerRadius: 5))
        }
    }
}
