//
//  PhotoLocationIndex.swift
//  EasySwiftUI
//
//  Created by Zander on 2026/02/01.
//

import Foundation
import SwiftData

/// 照片地点索引 - 记录每张照片的地理位置信息和关联的地点
@Model
final class PhotoLocationIndex {
    /// 照片唯一标识 (PHAsset.localIdentifier)
    @Attribute(.unique) var photoIdentifier: String
    
    /// 关联的地点名称 (可选，未解析时为 nil)
    var locationName: String?
    
    /// 照片拍摄位置的纬度
    var latitude: Double
    
    /// 照片拍摄位置的经度
    var longitude: Double
    
    /// 地理编码处理时间
    var processedAt: Date?
    
    /// 地理编码状态
    var geocodeStatus: GeocodeStatus
    
    init(photoIdentifier: String, latitude: Double, longitude: Double) {
        self.photoIdentifier = photoIdentifier
        self.latitude = latitude
        self.longitude = longitude
        self.geocodeStatus = .pending
    }
}

/// 地理编码状态
enum GeocodeStatus: Int, Codable {
    case pending = 0      // 待处理
    case processing = 1   // 处理中
    case completed = 2    // 已完成
    case failed = 3       // 失败
    case noLocation = 4   // 无法确定位置
}
