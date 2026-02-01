//
//  Zephyr.swift
//  Zephyr
//
//  Created by Arthur Ariel Sabintsev on 11/2/15.
//  Copyright © 2015 Arthur Ariel Sabintsev. All rights reserved.
//
// swiftlint:disable all
import Foundation
import UIKit

/// Enumerates the Local (`UserDefaults`) and Remote (`NSUbiquitousKeyValueStore`) data stores
enum ZephyrDataStore {
    case local
    case remote
}

@objcMembers
final class Zephyr: NSObject {
    /// If true, console log statements are enabled.
    static var debugEnabled = false

    /// If true, `NSUbiquitousKeyValueStore.synchronize()` will be called immediately after any change.
    static var syncUbiquitousKeyValueStoreOnChange = true

    /// Notification name posted when Zephyr receives updated data from iCloud.
    static let keysDidChangeOnCloudNotification = Notification.Name("ZephyrKeysDidChangeOnCloudNotification")

    /// The singleton instance.
    static let shared = Zephyr()

    private let zephyrSyncKey = "ZephyrSyncKey"
    private var monitoredKeys = [String]()
    private var registeredObservationKeys = [String]()
    private let zephyrQueue = DispatchQueue(label: "com.zephyr.queue")
    private var userDefaults: UserDefaults = .standard

    private var zephyrLocalStoreDictionary: [String: Any] {
        userDefaults.dictionaryRepresentation()
    }

    private var zephyrRemoteStoreDictionary: [String: Any] {
        NSUbiquitousKeyValueStore.default.dictionaryRepresentation
    }

    override init() {
        super.init()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(keysDidChangeOnCloud(notification:)),
            name: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(willEnterForeground(notification:)),
            name: UIApplication.willEnterForegroundNotification,
            object: nil
        )
        NSUbiquitousKeyValueStore.default.synchronize()
    }

    deinit {
        zephyrQueue.sync {
            for key in registeredObservationKeys {
                userDefaults.removeObserver(self, forKeyPath: key)
            }
        }
    }

    // MARK: - Public Sync Methods

    static func sync(keys: String...) {
        if !keys.isEmpty {
            sync(keys: keys)
            return
        }

        switch shared.dataStoreWithLatestData() {
        case .local:
            printGeneralSyncStatus(finished: false, destination: .remote)
            shared.zephyrQueue.sync { shared.syncToCloud() }
            printGeneralSyncStatus(finished: true, destination: .remote)
        case .remote:
            printGeneralSyncStatus(finished: false, destination: .local)
            shared.zephyrQueue.sync { shared.syncFromCloud() }
            printGeneralSyncStatus(finished: true, destination: .local)
        }
    }

    static func sync(keys: [String]) {
        switch shared.dataStoreWithLatestData() {
        case .local:
            printGeneralSyncStatus(finished: false, destination: .remote)
            shared.zephyrQueue.sync { shared.syncSpecificKeys(keys: keys, dataStore: .local) }
            printGeneralSyncStatus(finished: true, destination: .remote)
        case .remote:
            printGeneralSyncStatus(finished: false, destination: .local)
            shared.zephyrQueue.sync { shared.syncSpecificKeys(keys: keys, dataStore: .remote) }
            printGeneralSyncStatus(finished: true, destination: .local)
        }
    }

    static func sync(keys: String..., userDefaults: UserDefaults = .standard) {
        shared.userDefaults = userDefaults
        sync(keys: keys)
    }

    static func sync(keys: [String], userDefaults: UserDefaults = .standard) {
        shared.userDefaults = userDefaults
        sync(keys: keys)
    }

    // MARK: - Key Monitoring

    static func addKeysToBeMonitored(keys: [String]) {
        shared.zephyrQueue.sync {
            for key in keys where !shared.monitoredKeys.contains(key) {
                shared.monitoredKeys.append(key)
                shared.registerObserver(key: key)
            }
        }
    }

    static func addKeysToBeMonitored(keys: String...) {
        addKeysToBeMonitored(keys: keys)
    }

    static func removeKeysFromBeingMonitored(keys: [String]) {
        shared.zephyrQueue.sync {
            for key in keys where shared.monitoredKeys.contains(key) {
                shared.monitoredKeys.removeAll { $0 == key }
                shared.unregisterObserver(key: key)
            }
        }
    }

    static func removeKeysFromBeingMonitored(keys: String...) {
        removeKeysFromBeingMonitored(keys: keys)
    }
}

// MARK: - Helpers

private extension Zephyr {
    func dataStoreWithLatestData() -> ZephyrDataStore {
        guard let remoteDate = zephyrRemoteStoreDictionary[zephyrSyncKey] as? Date,
              let localDate = zephyrLocalStoreDictionary[zephyrSyncKey] as? Date else {
            if zephyrRemoteStoreDictionary[zephyrSyncKey] as? Date != nil {
                return .remote
            }
            return .local
        }
        return localDate.timeIntervalSince1970 > remoteDate.timeIntervalSince1970 ? .local : .remote
    }
}

// MARK: - Synchronizers

extension Zephyr {
    func syncSpecificKeys(keys: [String], dataStore: ZephyrDataStore) {
        for key in keys {
            switch dataStore {
            case .local:
                syncToCloud(key: key, value: zephyrLocalStoreDictionary[key])
            case .remote:
                syncFromCloud(key: key, value: zephyrRemoteStoreDictionary[key])
            }
        }
    }

    func syncToCloud(key: String? = nil, value: Any? = nil) {
        let ubiquitousStore = NSUbiquitousKeyValueStore.default
        ubiquitousStore.set(Date(), forKey: zephyrSyncKey)

        guard let key = key else {
            for (key, value) in zephyrLocalStoreDictionary {
                unregisterObserver(key: key)
                ubiquitousStore.set(value, forKey: key)
                Zephyr.printKeySyncStatus(key: key, value: value, destination: .remote)
                if Zephyr.syncUbiquitousKeyValueStoreOnChange {
                    ubiquitousStore.synchronize()
                }
                registerObserver(key: key)
            }
            return
        }

        unregisterObserver(key: key)

        if let value = value {
            ubiquitousStore.set(value, forKey: key)
        } else {
            ubiquitousStore.removeObject(forKey: key)
        }
        Zephyr.printKeySyncStatus(key: key, value: value, destination: .remote)

        if Zephyr.syncUbiquitousKeyValueStoreOnChange {
            ubiquitousStore.synchronize()
        }

        registerObserver(key: key)
    }

    func syncFromCloud(key: String? = nil, value: Any? = nil) {
        let defaults = userDefaults
        defaults.set(Date(), forKey: zephyrSyncKey)

        guard let key = key else {
            for (key, value) in zephyrRemoteStoreDictionary {
                unregisterObserver(key: key)
                defaults.set(value, forKey: key)
                Zephyr.printKeySyncStatus(key: key, value: value, destination: .local)
                registerObserver(key: key)
            }
            return
        }

        unregisterObserver(key: key)
        defaults.set(value, forKey: key)
        Zephyr.printKeySyncStatus(key: key, value: value, destination: .local)
        registerObserver(key: key)
    }
}

// MARK: - Observers

extension Zephyr {
    private func registerObserver(key: String) {
        guard key != zephyrSyncKey else { return }

        if !registeredObservationKeys.contains(key) {
            userDefaults.addObserver(self, forKeyPath: key, options: .new, context: nil)
            registeredObservationKeys.append(key)
        }

        Zephyr.printObservationStatus(key: key, subscribed: true)
    }

    private func unregisterObserver(key: String) {
        guard key != zephyrSyncKey else { return }

        if let index = registeredObservationKeys.firstIndex(of: key) {
            userDefaults.removeObserver(self, forKeyPath: key, context: nil)
            registeredObservationKeys.remove(at: index)
        }

        Zephyr.printObservationStatus(key: key, subscribed: false)
    }

    override func observeValue(
        forKeyPath keyPath: String?,
        of object: Any?,
        change: [NSKeyValueChangeKey: Any]?,
        context: UnsafeMutableRawPointer?
    ) {
        guard let keyPath = keyPath,
              let object = object,
              monitoredKeys.contains(keyPath) else { return }

        zephyrQueue.async {
            guard self.registeredObservationKeys.contains(keyPath) else { return }

            if object is UserDefaults {
                self.userDefaults.set(Date(), forKey: self.zephyrSyncKey)
            }
            self.syncSpecificKeys(keys: [keyPath], dataStore: .local)
        }
    }
}

// MARK: - Notification Handlers

@objc extension Zephyr {
    func willEnterForeground(notification: Notification) {
        NSUbiquitousKeyValueStore.default.synchronize()
    }

    func keysDidChangeOnCloud(notification: Notification) {
        guard notification.name == NSUbiquitousKeyValueStore.didChangeExternallyNotification,
              let userInfo = (notification as NSNotification).userInfo,
              let cloudKeys = userInfo[NSUbiquitousKeyValueStoreChangedKeysKey] as? [String],
              let localStoredDate = zephyrLocalStoreDictionary[zephyrSyncKey] as? Date,
              let remoteStoredDate = zephyrRemoteStoreDictionary[zephyrSyncKey] as? Date,
              remoteStoredDate.timeIntervalSince1970 > localStoredDate.timeIntervalSince1970 else { return }

        for key in monitoredKeys where cloudKeys.contains(key) {
            syncSpecificKeys(keys: [key], dataStore: .remote)
        }

        NotificationCenter.default.post(name: Zephyr.keysDidChangeOnCloudNotification, object: nil)
    }
}

// MARK: - Loggers

private extension Zephyr {
    static func printGeneralSyncStatus(finished: Bool, destination dataStore: ZephyrDataStore) {
        guard debugEnabled else { return }

        let destination = dataStore == .local ? "FROM iCloud" : "TO iCloud."
        let message = finished ? "Finished synchronization \(destination)" : "Started synchronization \(destination)"
        printStatus(status: message)
    }

    static func printKeySyncStatus(key: String, value: Any?, destination dataStore: ZephyrDataStore) {
        guard debugEnabled else { return }

        let destination = dataStore == .local ? "FROM iCloud" : "TO iCloud."
        let valueString = value.map { "'\($0)'" } ?? "'nil'"
        let message = "Synchronized key '\(key)' with value \(valueString) \(destination)"
        printStatus(status: message)
    }

    static func printObservationStatus(key: String, subscribed: Bool) {
        guard debugEnabled else { return }

        let subscriptionState = subscribed ? "Subscribed" : "Unsubscribed"
        let preposition = subscribed ? "for" : "from"
        let message = "\(subscriptionState) '\(key)' \(preposition) observation."
        printStatus(status: message)
    }

    static func printStatus(status: String) {
        guard debugEnabled else { return }
        logger.debug("[Zephyr] \(status)")
    }
}
