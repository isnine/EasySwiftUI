//
//  Album.swift
//  Recognize
//
//  Created by Zander Wang on 2018/9/2.
//

import Combine
import DifferenceKit
import Foundation

enum AlbumType {
    case thing
    case location
    case custom
    case local
    case similar
    case type
}

enum AlbumProperty {
    case things([String])
    case location([String])
    case time(start: Date?, end: Date?)
}

class Album {
    var photos: [Photo]
    var type: AlbumType
    var name: String
    var properties: [AlbumProperty]
    private var bag = Set<AnyCancellable>()
    var createTime: Date?
    init(photos: [Photo]? = nil, name: String, properties: [AlbumProperty] = [], type: AlbumType, createTime: Date? = Date()) {
        self.type = type
        self.name = name
        self.properties = properties
        self.photos = photos ?? []
        self.createTime = createTime

        initialSubscribe()
    }

    var key: String { name }

    private func initialSubscribe() {
        NotificationCenter.default.publisher(for: .photoDeleted)
            .sink { [weak self] notification in
                guard let ids = notification.userInfo?["ids"] as? [String] else { return }
                self?.photos.removeAll { ids.contains($0.id) }
            }
            .store(in: &bag)
    }
}

extension Album: NSCopying {
    func copy(with _: NSZone? = nil) -> Any {
        return Album(photos: photos, name: name, properties: properties, type: type)
    }
}

extension Album: Equatable {
    static func == (lhs: Album, rhs: Album) -> Bool {
        return lhs.key == rhs.key
    }
}

extension Album: Hashable {
    func hash(into hasher: inout Hasher) {
        if key.isEmpty {
            hasher.combine(createTime)
        } else {
            hasher.combine(key)
        }
    }
}

extension Album: Differentiable {}

extension Album: Identifiable {
    var id: String { key }
}

struct NewAlbum: Codable {
    var name: String
    var thingsChoice: [String]?
    var locationChoice: [String]?
    var beginTime: Date?
    var endTime: Date?

    init(name: String, classifyChoice: [String]?, locationChoice: [String]?, beginTime: Date?, endTime: Date?) {
        self.name = name
        self.thingsChoice = classifyChoice
        self.locationChoice = locationChoice
        self.beginTime = beginTime
        self.endTime = endTime
    }
}
