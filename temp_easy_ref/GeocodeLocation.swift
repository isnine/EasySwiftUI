//
//  GeocodeLocation.swift
//  Recognize
//
//  Created by Zander Wang on 2018/9/19.
//

import Foundation
import Photos

class GeocodeLocation {
    var waitingPhotos = [Photo]()
    var intervalTime: TimeInterval = 0.5

    private let geocoder = CLGeocoder()
    private let semaphore = DispatchSemaphore(value: 1)
    private let dispatchQueue = DispatchQueue(label: "name.wxz.easy.geocodeLocation", qos: .background)
    private var isGeocoding = false

    func startGeocode() {
        guard !isGeocoding else { return }
        isGeocoding = true

        dispatchQueue.async { [weak self] in
            guard let self else { return }

            while let photo = self.waitingPhotos.first {
                self.semaphore.wait()

                if let city = DataBase.shared.queryLocationByGeographic(with: photo) {
                    photo.city = city
                    PhotoDataManager.addLocationAlbum(photo)
                    DispatchQueue.main.async {
                        NotificationCenter.default.post(name: .locationAlbumsLoaded, object: nil)
                    }
                    self.semaphore.signal()
                } else if let location = photo.location {
                    self.reverseGeocode(location, with: photo) {
                        self.semaphore.signal()
                    }
                    Thread.sleep(forTimeInterval: self.intervalTime)
                } else {
                    self.semaphore.signal()
                }

                if let index = self.waitingPhotos.firstIndex(where: { $0 === photo }) {
                    self.waitingPhotos.remove(at: index)
                }
            }

            self.isGeocoding = false
        }
    }

    private func reverseGeocode(_ location: CLLocation, with photo: Photo, completion: (() -> Void)?) {
        geocoder.reverseGeocodeLocation(location) { [weak self] placemarks, error in
            guard let self else {
                completion?()
                return
            }

            if let placemark = placemarks?.first {
                let name = placemark.locality ?? placemark.subLocality ?? placemark.country
                photo.city = name ?? ""
                DataBase.shared.insertLocationIndex(with: photo, to: name)
                PhotoDataManager.addLocationAlbum(photo)
                DispatchQueue.main.async {
                    NotificationCenter.default.post(name: .locationAlbumsLoaded, object: nil)
                }
                self.intervalTime = 0.5
            } else {
                self.handleGeocodeError(error, for: photo)
            }

            completion?()
        }
    }

    private func handleGeocodeError(_ error: Error?, for photo: Photo) {
        if error.debugDescription.contains("8") {
            DataBase.shared.insertLocationIndex(with: photo, to: nil)
            intervalTime = 0
        } else {
            intervalTime = intervalTime < 0.5 ? 0.25 : intervalTime
        }

        intervalTime *= 2
        intervalTime = min(intervalTime, 64)
    }
}
