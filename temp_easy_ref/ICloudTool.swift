//
//  ICloudTool.swift
//  CreationData
//
//  Created by Zander Wang on 2018/5/10.
//

import Foundation

class ICloudTool {
    static func downloadFromICloud(fileName name: String, saveTo filePath: String) {
        let manager = FileManager.default
        let locationFileExist = manager.fileExists(atPath: filePath)

        guard let iCloudUrl = iCloudFilePath(byName: name),
              manager.isUbiquitousItem(at: iCloudUrl),
              !locationFileExist else {
            return
        }

        var data: Data?
        let coordinator = NSFileCoordinator(filePresenter: nil)
        coordinator.coordinate(readingItemAt: iCloudUrl, options: [], error: nil) { newURL in
            guard newURL != nil else { return }
            do {
                data = try Data(contentsOf: iCloudUrl)
            } catch {
                logger.error("\(error.localizedDescription)")
            }
        }
        manager.createFile(atPath: filePath, contents: data, attributes: nil)
    }

    static func uploadToICloud(_ name: String, withLocalFile file: String) {
        guard let iCloudUrl = iCloudFilePath(byName: name) else { return }

        let localFilePath = NSHomeDirectory() + "/Documents/" + file
        let manager = FileManager.default

        guard manager.fileExists(atPath: localFilePath) else { return }

        let data = try? Data(contentsOf: URL(fileURLWithPath: localFilePath))

        if manager.isUbiquitousItem(at: iCloudUrl) {
            do {
                try data?.write(to: iCloudUrl, options: .atomic)
            } catch {
                logger.error("\(error.localizedDescription)")
            }
        } else {
            let fileUrl = URL(fileURLWithPath: localFilePath)
            do {
                try manager.setUbiquitous(true, itemAt: fileUrl, destinationURL: iCloudUrl)
            } catch {
                logger.error("\(error.localizedDescription)")
            }
        }
    }

    private static func iCloudFilePath(byName name: String?) -> URL? {
        let manager = FileManager.default
        guard let url = manager.url(forUbiquityContainerIdentifier: nil) else {
            logger.info("iCloud not enabled")
            return nil
        }
        return URL(string: "\(url)\(name ?? "")")
    }

    private static func localFilePath(_ name: String) -> String {
        let paths = NSSearchPathForDirectoriesInDomains(.documentDirectory, .userDomainMask, true)
        return URL(fileURLWithPath: paths[0]).appendingPathComponent(name).absoluteString
    }
}
