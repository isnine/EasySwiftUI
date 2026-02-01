//
//  AlbumHelper.swift
//  VCFactory
//
//  Created by Zander Wang on 2018/9/19.
//

import Foundation
import Photos
import UIKit

class AlbumHelper {
    static func create(asset name: String, callBack: @escaping (Bool) -> Void) {
        PHPhotoLibrary.shared().performChanges({
            PHAssetCollectionChangeRequest.creationRequestForAssetCollection(withTitle: name)
        }) { isSuccess, _ in
            callBack(isSuccess)
        }
    }

    static func delete(asset assetAlbum: PHAssetCollection, callBack: @escaping (Bool) -> Void) {
        PHPhotoLibrary.shared().performChanges({
            PHAssetCollectionChangeRequest.deleteAssetCollections([assetAlbum] as NSFastEnumeration)
        }) { isSuccess, _ in
            callBack(isSuccess)
        }
    }

    static func findAlbum(with albumName: String) -> PHAssetCollection? {
        var assetCollection: PHAssetCollection?
        let list = PHAssetCollection
            .fetchAssetCollections(with: .album, subtype: .any, options: nil)
        list.enumerateObjects { album, _, stop in
            if albumName == album.localizedTitle {
                assetCollection = album
                stop.initialize(to: true)
            }
        }
        return assetCollection
    }

    static func saveAsset(_ assetAlbum: PHAssetCollection, with assets: [PHAsset], callBack: @escaping (Bool) -> Void) {
        PHPhotoLibrary.shared().performChanges({
            let albumChangeRequest = PHAssetCollectionChangeRequest(for: assetAlbum)
            albumChangeRequest?.addAssets(assets as NSFastEnumeration)
        }, completionHandler: { isSuccess, _ in
            callBack(isSuccess)
        })
    }

    static func createAndSave(_ albumName: String, with assets: [PHAsset], callBack: ((Bool) -> Void)?) {
        guard let assetAlbum = Self.findAlbum(with: albumName) else {
            Self.create(asset: albumName) { isSuccess in
                if isSuccess {
                    Self.createAndSave(albumName, with: assets, callBack: callBack)
                } else {
                    callBack?(false)
                }
            }
            return
        }
        Self.saveAsset(assetAlbum, with: assets) { isSuccess in
            callBack?(isSuccess)
        }
    }

    static func isAppAlbum(_ key: String) -> Bool {
        false
    }

    static func showAddLocalAlert(actions: [UIAlertAction] = [], callBack: ((String) -> Void)?) -> UIAlertController {
        let alertController = UIAlertController(
            title: NSLocalizedString("Add Album", comment: "Add album dialog title"),
            message: NSLocalizedString("Select the local album you want to add", comment: "Add album dialog message"),
            preferredStyle: .actionSheet
        )

        alertController.addAction(UIAlertAction(
            title: NSLocalizedString("cancel", comment: "Cancel button"),
            style: .cancel,
            handler: nil
        ))
        let myAlbums = PhotoDataManager.shared.systemDictionary.filter { !Self.isAppAlbum($0.key) }
        for album in myAlbums {
            alertController.addAction(UIAlertAction(title: "\(album.key)(\(album.value.photos.count))", style: UIAlertAction.Style.default, handler: { _ in
//                store.dispatch(AlbumAction.insertLocalAlbums(name: album.key))
                callBack?(album.key)
            }))
        }
        return alertController
    }

    static func showNewLocalAlert(callBack: ((String?) -> Void)?) -> UIAlertController {
        let alertController = UIAlertController(
            title: NSLocalizedString("Enter the name of the album you want to create", comment: "New album dialog title"),
            message: NSLocalizedString("Create system local album", comment: "New album dialog message"),
            preferredStyle: .alert
        )

        alertController.addTextField { textfield in
            textfield.placeholder = NSLocalizedString("Create system local album", comment: "Album name placeholder")
        }

        alertController.addAction(UIAlertAction(
            title: NSLocalizedString("cancel", comment: "Cancel button"),
            style: .cancel
        ) { _ in })

        alertController.addAction(UIAlertAction(
            title: NSLocalizedString("Create", comment: "Create button"),
            style: .default
        ) { _ in
            guard let nameStr = alertController.textFields![0].text else { callBack?(nil); return }
            create(asset: nameStr) { isSuccess in
                guard isSuccess else { callBack?(nil); return }
                callBack?(nameStr)
            }
        })

        return alertController
    }

    func writeToPhotoAlbum(image: UIImage) {
        UIImageWriteToSavedPhotosAlbum(image, self, nil, nil)
        NoticeHelper.showNotice(
            NSLocalizedString("Photo saved successfully. You can find it in the 'All Photos' Page", comment: "Save success message"),
            theme: .success,
            duration: .seconds(seconds: 3)
        )
    }
}

struct ApplicationMemoryCurrentUsage {
    var usage: Double = 0.0
    var total: Double = 0.0
    var ratio: Double = 0.0
}

extension AlbumHelper {
    static func reportMemory() -> ApplicationMemoryCurrentUsage {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size) / 4

        let kerr: kern_return_t = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: 1) {
                task_info(mach_task_self_,
                          task_flavor_t(MACH_TASK_BASIC_INFO),
                          $0,
                          &count)
            }
        }

        guard kerr == KERN_SUCCESS else {
            return ApplicationMemoryCurrentUsage()
        }

        let usage = info.resident_size / (1024 * 1024)
        let total = ProcessInfo.processInfo.physicalMemory / (1024 * 1024)
        let ratio = Double(usage) / Double(total)
        return ApplicationMemoryCurrentUsage(usage: Double(usage), total: Double(total), ratio: ratio)
    }
}
