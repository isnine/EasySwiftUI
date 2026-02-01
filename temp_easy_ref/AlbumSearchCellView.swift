//
//  AlbumSearchCellView.swift
//  easy
//
//  Created by Zander Wang on 2026/01/30.
//

import Photos
import SwiftUI

struct AlbumSearchCellView: View {

    // MARK: - Properties

    let album: Album
    private let cellSize: CGFloat = 179.0.fit
    private let mainImageSize: CGFloat = 119.0.fit
    private let smallImageWidth: CGFloat = 58.5.fit
    private let smallImageHeight: CGFloat = 59.0.fit

    @State private var thumbnails: [UIImage?] = [nil, nil, nil]

    // MARK: - Body

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            imageGrid
            albumInfo
        }
        .frame(width: cellSize, height: cellSize)
        .background(Color(red: 246 / 255, green: 246 / 255, blue: 246 / 255))
        .clipShape(RoundedRectangle(cornerRadius: 5))
        .task {
            await loadThumbnails()
        }
    }
}

// MARK: - Subviews

private extension AlbumSearchCellView {
    var imageGrid: some View {
        HStack(spacing: 1) {
            thumbnailImage(thumbnails[0], size: CGSize(width: mainImageSize, height: mainImageSize))

            VStack(spacing: 1) {
                thumbnailImage(thumbnails[1], size: CGSize(width: smallImageWidth, height: smallImageHeight))

                thumbnailImage(thumbnails[2], size: CGSize(width: smallImageWidth, height: smallImageHeight))
            }
        }
    }

    var albumInfo: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(NSLocalizedString(album.key, comment: ""))
                .font(.custom("PingFangSC-Light", size: 15))
                .foregroundColor(Color(red: 56 / 255, green: 63 / 255, blue: 62 / 255))
                .lineLimit(1)

            Text("\(album.photos.count)")
                .font(.custom("Apercu-Bold", size: 11))
                .foregroundColor(Color(red: 204 / 255, green: 211 / 255, blue: 211 / 255))
        }
        .padding(.leading, 12)
        .padding(.top, 9)
        .padding(.bottom, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    func thumbnailImage(_ image: UIImage?, size: CGSize) -> some View {
        if let image {
            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: size.width, height: size.height)
                .clipped()
        }
        else {
            Color(red: 230 / 255, green: 230 / 255, blue: 230 / 255)
                .frame(width: size.width, height: size.height)
        }
    }
}

// MARK: - Thumbnail Loading

private extension AlbumSearchCellView {
    func loadThumbnails() async {
        let assets = album.photos.prefix(3).map { $0.asset }
        let images = await ThumbnailLoader.shared.loadThumbnails(for: Array(assets))

        await MainActor.run {
            thumbnails = images + Array(repeating: nil, count: max(0, 3 - images.count))
        }
    }
}
