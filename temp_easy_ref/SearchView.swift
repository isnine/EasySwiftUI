//
//  SearchView.swift
//  easy
//
//  Created by Zander Wang on 2026/01/30.
//

import Combine
import SwiftUI
import UIKit

// MARK: - SearchView

struct SearchView: View {

    // MARK: - Properties

    @State private var searchText = ""
    @State private var albums: [Album] = []
    @State private var debouncedText = ""

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
    ]

    // MARK: - Body

    var body: some View {
        VStack(spacing: 0) {
            searchBar
            content
        }
        .background(Color.white)
        .navigationBarTitleDisplayMode(.inline)
        .navigationTitle(NSLocalizedString("search_title", comment: "Search"))
        .onChange(of: searchText) { _, newValue in
            debounceSearch(keyword: newValue)
        }
    }
}

// MARK: - Subviews

private extension SearchView {
    var searchBar: some View {
        HStack {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.gray)

            TextField(
                NSLocalizedString("search_albums_placeholder", comment: "Search albums placeholder"),
                text: $searchText
            )
            .textFieldStyle(.plain)
            .submitLabel(.search)

            if !searchText.isEmpty {
                Button {
                    searchText = ""
                }
                label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.gray)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color(UIColor.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    @ViewBuilder
    var content: some View {
        if searchText.isEmpty {
            emptyHintView(
                text: NSLocalizedString("search_empty_hint", comment: "Enter text to search albums")
            )
        }
        else if albums.isEmpty {
            emptyHintView(
                text: NSLocalizedString("search_no_results", comment: "No albums found")
            )
        }
        else {
            albumGrid
        }
    }

    func emptyHintView(text: String) -> some View {
        Text(text)
            .font(.custom("PingFangSC-Light", size: 16))
            .foregroundColor(Color(red: 128 / 255, green: 138 / 255, blue: 138 / 255))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 40)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    var albumGrid: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 12.fit) {
                ForEach(albums, id: \.key) { album in
                    NavigationLink {
                        AlbumPhotoListView(album: album)
                    }
                    label: {
                        AlbumSearchCellView(album: album)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 22.fit)
            .padding(.top, 10)
            .padding(.bottom, 66.fit)
        }
        .scrollDismissesKeyboard(.interactively)
    }
}

// MARK: - Search Logic

private extension SearchView {
    func debounceSearch(keyword: String) {
        Task {
            try? await Task.sleep(for: .milliseconds(200))

            guard keyword == searchText
            else {
                return
            }

            await performSearch(keyword: keyword)
        }
    }

    @MainActor
    func performSearch(keyword: String) {
        guard !keyword.isEmpty
        else {
            albums = []
            return
        }

        let allAlbums = getAllAlbums()
        albums = allAlbums.filter {
            NSLocalizedString($0.key, comment: "").localizedCaseInsensitiveContains(keyword)
        }.sorted { $0.photos.count > $1.photos.count }
    }

    func getAllAlbums() -> [Album] {
        var allAlbums: [Album] = []

        allAlbums.append(contentsOf: PhotoDataManager.shared.categoryAlbums.values)
        allAlbums.append(contentsOf: PhotoDataManager.shared.thingAlbums.values)
        allAlbums.append(contentsOf: PhotoDataManager.shared.locationAlbums.values)
        allAlbums.append(contentsOf: PhotoDataManager.shared.typeDictionary.values)

        return allAlbums
    }
}
