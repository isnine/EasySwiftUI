//
//  LocationData.swift
//  EasySwiftUI
//
//  Created by Zander on 2026/02/01.
//

import Foundation
import SwiftData

/// 地点数据模型 - 存储唯一的地点名称
@Model
final class LocationData {
    /// 地点名称 (唯一标识)
    @Attribute(.unique) var name: String
    
    /// 代表性坐标 (用于地图显示)
    var latitude: Double?
    var longitude: Double?
    
    /// 创建时间
    var createdAt: Date
    
    /// 关联的照片数量 (缓存值，加速查询)
    var photoCount: Int
    
    init(name: String, latitude: Double? = nil, longitude: Double? = nil) {
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
        self.createdAt = Date()
        self.photoCount = 0
    }
}
