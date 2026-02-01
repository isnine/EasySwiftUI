//
//  Zephyr+Sync.swift
//  easy
//
//  Created by Zander Wang on 2019/5/15.
//  Copyright © 2019 Zander Wang. All rights reserved.
//

import SwiftyUserDefaults

extension Zephyr {
    private static let syncKeys = [
        DefaultsKeys.locationAlbumsKey,
        DefaultsKeys.customAlbumsKey,
        DefaultsKeys.syncTimeKey
    ]

    static func syncToiCloud() {
        Zephyr.shared.syncSpecificKeys(keys: syncKeys, dataStore: .local)
    }

    static func syncFromiCloud() {
        Zephyr.shared.syncSpecificKeys(keys: syncKeys, dataStore: .remote)
    }
}
