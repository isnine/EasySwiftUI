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
    
    /// 四舍五入后的纬度 (保留0位小数，约100公里精度)
    /// 用于快速匹配附近位置，避免重复调用 CLGeocoder
    @Attribute(.spotlight) var roundedLatitude: Double
    
    /// 四舍五入后的经度 (保留0位小数，约100公里精度)
    /// 用于快速匹配附近位置，避免重复调用 CLGeocoder
    @Attribute(.spotlight) var roundedLongitude: Double
    
    /// 地理编码处理时间
    var processedAt: Date?
    
    /// 地理编码状态 (存储为 Int 以支持 #Predicate 查询)
    var geocodeStatusRaw: Int
    
    /// 地理编码状态的类型安全访问器
    var geocodeStatus: GeocodeStatus {
        get { GeocodeStatus(rawValue: geocodeStatusRaw) ?? .pending }
        set { geocodeStatusRaw = newValue.rawValue }
    }
    
    init(photoIdentifier: String, latitude: Double, longitude: Double) {
        self.photoIdentifier = photoIdentifier
        self.latitude = latitude
        self.longitude = longitude
        // 将经纬度四舍五入到0位小数（约100公里精度），视为同一城市
        self.roundedLatitude = latitude.roundedTo(places: 0)
        self.roundedLongitude = longitude.roundedTo(places: 0)
        self.geocodeStatusRaw = GeocodeStatus.pending.rawValue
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

// MARK: - Double Rounding Extension

extension Double {
    /// 将 Double 值四舍五入到指定小数位数
    /// - Parameter places: 保留的小数位数，默认为 0
    /// - Returns: 四舍五入后的值
    ///
    /// 在地理坐标中：
    /// - 0 位小数 ≈ 111 公里 (城市级别，用于缓存)
    /// - 1 位小数 ≈ 11.1 公里
    /// - 2 位小数 ≈ 1.1 公里 (街区级别)
    /// - 3 位小数 ≈ 111 米
    func roundedTo(places: Int = 0) -> Double {
        let multiplier = pow(10.0, Double(places))
        return floor(self * multiplier) / multiplier
    }
}
