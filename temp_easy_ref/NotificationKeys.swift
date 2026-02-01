//
//  NotificationKeys.swift
//  easy
//
//  Created by Zander Wang on 2020/12/27.
//  Copyright 2020 Zander Wang. All rights reserved.
//

import Foundation

extension Notification.Name {
    static let photoDeleted = Notification.Name("photoDeleted")
    static let photoAdded = Notification.Name("photoAdded")
    static let albumChanged = Notification.Name("albumChanged")
    static let photosLoaded = Notification.Name("photosLoaded")
    
    // Album loading notifications
    static let categoryAlbumsLoaded = Notification.Name("categoryAlbumsLoaded")
    static let thingAlbumsLoaded = Notification.Name("thingAlbumsLoaded")
    static let locationAlbumsLoaded = Notification.Name("locationAlbumsLoaded")
    static let typeAlbumsLoaded = Notification.Name("typeAlbumsLoaded")
    static let localAlbumsLoaded = Notification.Name("localAlbumsLoaded")
}
