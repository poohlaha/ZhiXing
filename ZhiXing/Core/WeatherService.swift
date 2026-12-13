//
//  WeatherService.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import CoreLocation
import Foundation
import UIKit

// MARK: - 城市与天气模型

struct WeatherCity: Codable, Equatable, Identifiable {
    let id: String
    var name: String
    var region: String
    var latitude: Double
    var longitude: Double
    var isCurrentLocation: Bool

    init(
        id: String? = nil,
        name: String,
        region: String,
        latitude: Double,
        longitude: Double,
        isCurrentLocation: Bool = false
    ) {
        self.id = id ?? (isCurrentLocation ? "gps_current_location" : "\(name)_\(String(format: "%.2f", latitude))_\(String(format: "%.2f", longitude))")
        self.name = name
        self.region = region
        self.latitude = latitude
        self.longitude = longitude
        self.isCurrentLocation = isCurrentLocation
    }
}

struct WeatherHourlyItem: Codable {
    let timeText: String
    let weatherCode: Int
    let isDay: Bool
    let temperature: Int
    let precipitationProbability: Int
    let windSpeedKmh: Double

    enum CodingKeys: String, CodingKey {
        case timeText
        case weatherCode
        case isDay
        case temperature
        case precipitationProbability
        case windSpeedKmh
    }

    init(
        timeText: String,
        weatherCode: Int,
        isDay: Bool,
        temperature: Int,
        precipitationProbability: Int,
        windSpeedKmh: Double = 0
    ) {
        self.timeText = timeText
        self.weatherCode = weatherCode
        self.isDay = isDay
        self.temperature = temperature
        self.precipitationProbability = precipitationProbability
        self.windSpeedKmh = windSpeedKmh
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        timeText = try container.decode(String.self, forKey: .timeText)
        weatherCode = try container.decode(Int.self, forKey: .weatherCode)
        isDay = try container.decode(Bool.self, forKey: .isDay)
        temperature = try container.decode(Int.self, forKey: .temperature)
        precipitationProbability = try container.decode(Int.self, forKey: .precipitationProbability)
        windSpeedKmh = try container.decodeIfPresent(Double.self, forKey: .windSpeedKmh) ?? 0
    }
}

struct WeatherAlertSummary {
    let headline: String
    let detail: String
    let source: String
}

struct WeatherDailyItem: Codable {
    let dateString: String
    let dayLabel: String
    let weatherCode: Int
    let minTemp: Int
    let maxTemp: Int
    let precipitationProbability: Int
}

struct WeatherSnapshot: Codable {
    let city: WeatherCity
    let temperature: Int
    let apparentTemperature: Int
    let highTemp: Int
    let lowTemp: Int
    let weatherCode: Int
    let isDay: Bool
    let humidity: Int
    let dewPoint: Int?
    let windSpeedKmh: Double
    let windDirectionDegrees: Double
    let uvIndex: Double
    let surfacePressureHpa: Int?
    let visibilityMeters: Double?
    let todayPrecipitationMm: Double
    let tomorrowPrecipitationMm: Double
    let sunrise: String
    let sunset: String
    let aqi: Int?
    let hourly: [WeatherHourlyItem]
    let daily: [WeatherDailyItem]
    let updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case city, temperature, apparentTemperature, highTemp, lowTemp, weatherCode, isDay
        case humidity, dewPoint, windSpeedKmh, windDirectionDegrees, uvIndex
        case surfacePressureHpa, visibilityMeters, todayPrecipitationMm, tomorrowPrecipitationMm
        case sunrise, sunset, aqi, hourly, daily, updatedAt
    }

    init(
        city: WeatherCity,
        temperature: Int,
        apparentTemperature: Int,
        highTemp: Int,
        lowTemp: Int,
        weatherCode: Int,
        isDay: Bool,
        humidity: Int,
        dewPoint: Int? = nil,
        windSpeedKmh: Double,
        windDirectionDegrees: Double,
        uvIndex: Double,
        surfacePressureHpa: Int? = nil,
        visibilityMeters: Double? = nil,
        todayPrecipitationMm: Double = 0,
        tomorrowPrecipitationMm: Double = 0,
        sunrise: String,
        sunset: String,
        aqi: Int?,
        hourly: [WeatherHourlyItem],
        daily: [WeatherDailyItem],
        updatedAt: Date
    ) {
        self.city = city
        self.temperature = temperature
        self.apparentTemperature = apparentTemperature
        self.highTemp = highTemp
        self.lowTemp = lowTemp
        self.weatherCode = weatherCode
        self.isDay = isDay
        self.humidity = humidity
        self.dewPoint = dewPoint
        self.windSpeedKmh = windSpeedKmh
        self.windDirectionDegrees = windDirectionDegrees
        self.uvIndex = uvIndex
        self.surfacePressureHpa = surfacePressureHpa
        self.visibilityMeters = visibilityMeters
        self.todayPrecipitationMm = todayPrecipitationMm
        self.tomorrowPrecipitationMm = tomorrowPrecipitationMm
        self.sunrise = sunrise
        self.sunset = sunset
        self.aqi = aqi
        self.hourly = hourly
        self.daily = daily
        self.updatedAt = updatedAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        city = try c.decode(WeatherCity.self, forKey: .city)
        temperature = try c.decode(Int.self, forKey: .temperature)
        apparentTemperature = try c.decode(Int.self, forKey: .apparentTemperature)
        highTemp = try c.decode(Int.self, forKey: .highTemp)
        lowTemp = try c.decode(Int.self, forKey: .lowTemp)
        weatherCode = try c.decode(Int.self, forKey: .weatherCode)
        isDay = try c.decode(Bool.self, forKey: .isDay)
        humidity = try c.decode(Int.self, forKey: .humidity)
        dewPoint = try c.decodeIfPresent(Int.self, forKey: .dewPoint)
        windSpeedKmh = try c.decode(Double.self, forKey: .windSpeedKmh)
        windDirectionDegrees = try c.decode(Double.self, forKey: .windDirectionDegrees)
        uvIndex = try c.decode(Double.self, forKey: .uvIndex)
        surfacePressureHpa = try c.decodeIfPresent(Int.self, forKey: .surfacePressureHpa)
        visibilityMeters = try c.decodeIfPresent(Double.self, forKey: .visibilityMeters)
        todayPrecipitationMm = try c.decodeIfPresent(Double.self, forKey: .todayPrecipitationMm) ?? 0
        tomorrowPrecipitationMm = try c.decodeIfPresent(Double.self, forKey: .tomorrowPrecipitationMm) ?? 0
        sunrise = try c.decode(String.self, forKey: .sunrise)
        sunset = try c.decode(String.self, forKey: .sunset)
        aqi = try c.decodeIfPresent(Int.self, forKey: .aqi)
        hourly = try c.decode([WeatherHourlyItem].self, forKey: .hourly)
        daily = try c.decode([WeatherDailyItem].self, forKey: .daily)
        updatedAt = try c.decode(Date.self, forKey: .updatedAt)
    }

    var conditionText: String {
        WeatherCodeHelper.description(for: weatherCode)
    }

    var symbolName: String {
        WeatherCodeHelper.symbolName(for: weatherCode, isDay: isDay)
    }

    var aqiBadgeText: String? {
        guard let aqi else { return nil }
        let level: String
        switch aqi {
        case ...50: level = "空气优"
        case 51 ... 100: level = "空气良"
        case 101 ... 150: level = "轻度污染"
        case 151 ... 200: level = "中度污染"
        default: level = "重度污染"
        }
        return "\(level) · AQI \(aqi)"
    }

    var windLevelText: String {
        let kmh = windSpeedKmh
        switch kmh {
        case ..<1: return "0 级"
        case 1 ..< 6: return "1 级"
        case 6 ..< 12: return "2 级"
        case 12 ..< 20: return "3 级"
        case 20 ..< 29: return "4 级"
        case 29 ..< 39: return "5 级"
        case 39 ..< 50: return "6 级"
        default: return "7 级+"
        }
    }

    var windDirectionText: String {
        let dirs = ["北风", "东北风", "东风", "东南风", "南风", "西南风", "西风", "西北风"]
        let idx = Int(((windDirectionDegrees + 22.5).truncatingRemainder(dividingBy: 360)) / 45.0)
        return dirs[max(0, min(dirs.count - 1, idx))]
    }

    var uvLevelText: String {
        switch uvIndex {
        case ..<3: return "较弱"
        case 3 ..< 6: return "中等"
        case 6 ..< 8: return "较强"
        default: return "很强"
        }
    }

    var adviceText: String {
        var parts: [String] = []
        if WeatherCodeHelper.isRainy(weatherCode) {
            parts.append("今日有降水，出门请携带雨具并注意防滑")
        } else if WeatherCodeHelper.isSnowy(weatherCode) {
            parts.append("有降雪天气，路面可能湿滑结冰，注意防寒保暖")
        }

        if temperature <= 5 {
            parts.append("气温偏低，建议穿羽绒服或厚大衣")
        } else if temperature <= 15 {
            parts.append("体感微凉，建议穿风衣、夹克或针织外套")
        } else if temperature <= 25 {
            parts.append("温度适宜，穿长袖或薄外套即可")
        } else {
            parts.append("天气较热，建议穿透气短袖并注意补水")
        }

        if highTemp - lowTemp >= 10 {
            parts.append("昼夜温差较大（\(highTemp - lowTemp)°C），早晚注意添衣")
        }
        if uvIndex >= 6 {
            parts.append("紫外线较强，户外注意防晒")
        }
        return parts.joined(separator: "；") + "。"
    }

    /// 基于实时与未来 24 小时气象数据自动生成的异常天气预警
    var alertSummary: WeatherAlertSummary? {
        var tags: [String] = []
        let codes = [weatherCode] + hourly.prefix(12).map(\.weatherCode)

        if codes.contains(where: { $0 == 45 || $0 == 48 }) {
            tags.append("大雾")
        }
        if codes.contains(where: { [95, 96, 99].contains($0) }) {
            tags.append("雷阵雨")
        } else if codes.contains(where: { [65, 81, 82].contains($0) }) {
            tags.append("强降雨")
        }
        if codes.contains(where: { [56, 57, 66, 67, 73, 75, 77, 85, 86].contains($0) }) {
            tags.append("降雪/道路结冰")
        }
        if windSpeedKmh >= 39 || hourly.prefix(12).contains(where: { $0.windSpeedKmh >= 39 }) {
            tags.append("大风")
        }
        if temperature >= 35 || highTemp >= 36 {
            tags.append("高温")
        }
        if temperature <= 0 || lowTemp <= -2 {
            tags.append("低温防寒")
        }
        if let aqi, aqi >= 150 {
            tags.append("空气污染")
        }

        guard let primary = tags.first else { return nil }
        let headline = tags.count > 1 ? "\(primary)及其他 \(tags.count - 1) 则" : "\(primary)提醒"
        let detail = "预警生效中：\(tags.joined(separator: "、"))，请注意出行安全。"
        return WeatherAlertSummary(
            headline: headline,
            detail: detail,
            source: "基于实时气象数据智能预警"
        )
    }
}

// MARK: - WMO 天气编码映射

enum WeatherCodeHelper {
    static func description(for code: Int) -> String {
        switch code {
        case 0: return "晴"
        case 1: return "晴间多云"
        case 2: return "多云"
        case 3: return "阴"
        case 45, 48: return "雾"
        case 51, 53, 55: return "毛毛雨"
        case 56, 57: return "冻雨"
        case 61: return "小雨"
        case 63: return "中雨"
        case 65: return "大雨"
        case 66, 67: return "冻雨"
        case 71: return "小雪"
        case 73: return "中雪"
        case 75, 77: return "大雪"
        case 80, 81: return "阵雨"
        case 82: return "暴雨"
        case 85, 86: return "阵雪"
        case 95, 96, 99: return "雷阵雨"
        default: return "多云"
        }
    }

    static func symbolName(for code: Int, isDay: Bool) -> String {
        switch code {
        case 0:
            return isDay ? "sun.max.fill" : "moon.stars.fill"
        case 1, 2:
            return isDay ? "cloud.sun.fill" : "cloud.moon.fill"
        case 3:
            return "cloud.fill"
        case 45, 48:
            return "cloud.fog.fill"
        case 51, 53, 55, 61, 80:
            return "cloud.drizzle.fill"
        case 56, 57, 63, 65, 66, 67, 81, 82:
            return "cloud.rain.fill"
        case 71, 73, 75, 77, 85, 86:
            return "cloud.snow.fill"
        case 95, 96, 99:
            return "cloud.bolt.rain.fill"
        default:
            return isDay ? "cloud.sun.fill" : "cloud.moon.fill"
        }
    }

    static func isRainy(_ code: Int) -> Bool {
        [51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 80, 81, 82, 95, 96, 99].contains(code)
    }

    static func isSnowy(_ code: Int) -> Bool {
        [71, 73, 75, 77, 85, 86].contains(code)
    }

    /// 随天气类型与深浅色模式自适应的渐变配色
    static func gradientColors(for code: Int, isDay: Bool, isDark: Bool) -> [UIColor] {
        if !isDay {
            return isDark
                ? [UIColor(red: 0.16, green: 0.18, blue: 0.30, alpha: 1), UIColor(red: 0.11, green: 0.12, blue: 0.20, alpha: 1)]
                : [UIColor(red: 0.24, green: 0.26, blue: 0.44, alpha: 1), UIColor(red: 0.17, green: 0.19, blue: 0.33, alpha: 1)]
        }
        if isRainy(code) {
            return isDark
                ? [UIColor(red: 0.20, green: 0.28, blue: 0.40, alpha: 1), UIColor(red: 0.15, green: 0.18, blue: 0.28, alpha: 1)]
                : [UIColor(red: 0.28, green: 0.40, blue: 0.58, alpha: 1), UIColor(red: 0.24, green: 0.28, blue: 0.44, alpha: 1)]
        }
        if isSnowy(code) {
            return isDark
                ? [UIColor(red: 0.24, green: 0.33, blue: 0.42, alpha: 1), UIColor(red: 0.18, green: 0.22, blue: 0.30, alpha: 1)]
                : [UIColor(red: 0.36, green: 0.52, blue: 0.66, alpha: 1), UIColor(red: 0.30, green: 0.36, blue: 0.48, alpha: 1)]
        }
        if code == 0 || code == 1 {
            return isDark
                ? [UIColor(red: 0.25, green: 0.34, blue: 0.54, alpha: 1), UIColor(red: 0.28, green: 0.24, blue: 0.42, alpha: 1)]
                : [UIColor(red: 0.30, green: 0.54, blue: 0.86, alpha: 1), AppTheme.primaryColor]
        }
        return isDark
            ? [UIColor(red: 0.26, green: 0.28, blue: 0.38, alpha: 1), UIColor(red: 0.22, green: 0.20, blue: 0.32, alpha: 1)]
            : [UIColor(red: 0.38, green: 0.44, blue: 0.56, alpha: 1), AppTheme.primaryColor]
    }
}

// MARK: - 内置中国热门与 A-Z 城市库

struct WeatherCityGroup {
    let letter: String
    let cities: [WeatherCity]
}

enum WeatherCityCatalog {
    static let hotCities: [WeatherCity] = [
        city("北京", "北京市", 39.9042, 116.4074),
        city("上海", "上海市", 31.2304, 121.4737),
        city("广州", "广东省", 23.1291, 113.2644),
        city("深圳", "广东省", 22.5431, 114.0579),
        city("杭州", "浙江省", 30.2741, 120.1551),
        city("成都", "四川省", 30.5728, 104.0668),
        city("南京", "江苏省", 32.0603, 118.7969),
        city("武汉", "湖北省", 30.5928, 114.3055),
        city("西安", "陕西省", 34.3416, 108.9398),
        city("重庆", "重庆市", 29.5630, 106.5516),
        city("苏州", "江苏省", 31.2989, 120.5853),
        city("厦门", "福建省", 24.4798, 118.0894),
    ]

    static let allGroups: [WeatherCityGroup] = [
        WeatherCityGroup(letter: "A", cities: [
            city("安庆", "安徽省", 30.5429, 117.0635),
            city("鞍山", "辽宁省", 41.1085, 122.9946),
            city("安阳", "河南省", 36.0976, 114.3928),
        ]),
        WeatherCityGroup(letter: "B", cities: [
            city("北京", "北京市", 39.9042, 116.4074),
            city("保定", "河北省", 38.8740, 115.4646),
            city("包头", "内蒙古", 40.6574, 109.8404),
            city("北海", "广西", 21.4813, 109.1199),
        ]),
        WeatherCityGroup(letter: "C", cities: [
            city("成都", "四川省", 30.5728, 104.0668),
            city("重庆", "重庆市", 29.5630, 106.5516),
            city("长沙", "湖南省", 28.2282, 112.9388),
            city("长春", "吉林省", 43.8171, 125.3235),
            city("常州", "江苏省", 31.8112, 119.9741),
        ]),
        WeatherCityGroup(letter: "D", cities: [
            city("大连", "辽宁省", 38.9140, 121.6147),
            city("东莞", "广东省", 23.0207, 113.7518),
            city("大理", "云南省", 25.6065, 100.2676),
            city("大同", "山西省", 40.0768, 113.3001),
        ]),
        WeatherCityGroup(letter: "F", cities: [
            city("福州", "福建省", 26.0745, 119.2965),
            city("佛山", "广东省", 23.0215, 113.1214),
        ]),
        WeatherCityGroup(letter: "G", cities: [
            city("广州", "广东省", 23.1291, 113.2644),
            city("贵阳", "贵州省", 26.6470, 106.6302),
            city("桂林", "广西", 25.2736, 110.2900),
        ]),
        WeatherCityGroup(letter: "H", cities: [
            city("杭州", "浙江省", 30.2741, 120.1551),
            city("哈尔滨", "黑龙江省", 45.8038, 126.5349),
            city("合肥", "安徽省", 31.8206, 117.2272),
            city("海口", "海南省", 20.0440, 110.1999),
            city("呼和浩特", "内蒙古", 40.8426, 111.7492),
            city("惠州", "广东省", 23.1118, 114.4162),
        ]),
        WeatherCityGroup(letter: "J", cities: [
            city("济南", "山东省", 36.6512, 117.1201),
            city("嘉兴", "浙江省", 30.7468, 120.7555),
            city("金华", "浙江省", 29.0791, 119.6474),
            city("九江", "江西省", 29.7051, 116.0019),
        ]),
        WeatherCityGroup(letter: "K", cities: [
            city("昆明", "云南省", 24.8801, 102.8329),
            city("开封", "河南省", 34.7972, 114.3076),
        ]),
        WeatherCityGroup(letter: "L", cities: [
            city("兰州", "甘肃省", 36.0611, 103.8343),
            city("拉萨", "西藏", 29.6525, 91.1721),
            city("洛阳", "河南省", 34.6197, 112.4540),
            city("丽江", "云南省", 26.8550, 100.2277),
        ]),
        WeatherCityGroup(letter: "N", cities: [
            city("南京", "江苏省", 32.0603, 118.7969),
            city("宁波", "浙江省", 29.8683, 121.5440),
            city("南昌", "江西省", 28.6829, 115.8582),
            city("南宁", "广西", 22.8170, 108.3665),
            city("南通", "江苏省", 31.9802, 120.8943),
        ]),
        WeatherCityGroup(letter: "Q", cities: [
            city("青岛", "山东省", 36.0671, 120.3826),
            city("泉州", "福建省", 24.8741, 118.6757),
            city("秦皇岛", "河北省", 39.9354, 119.6005),
        ]),
        WeatherCityGroup(letter: "S", cities: [
            city("上海", "上海市", 31.2304, 121.4737),
            city("深圳", "广东省", 22.5431, 114.0579),
            city("苏州", "江苏省", 31.2989, 120.5853),
            city("沈阳", "辽宁省", 41.8057, 123.4315),
            city("石家庄", "河北省", 38.0428, 114.5149),
            city("三亚", "海南省", 18.2528, 109.5119),
            city("绍兴", "浙江省", 30.0297, 120.5803),
        ]),
        WeatherCityGroup(letter: "T", cities: [
            city("天津", "天津市", 39.3434, 117.3616),
            city("太原", "山西省", 37.8706, 112.5489),
            city("台州", "浙江省", 28.6564, 121.4208),
            city("唐山", "河北省", 39.6309, 118.1802),
        ]),
        WeatherCityGroup(letter: "W", cities: [
            city("武汉", "湖北省", 30.5928, 114.3055),
            city("无锡", "江苏省", 31.4912, 120.3119),
            city("温州", "浙江省", 27.9938, 120.6994),
            city("乌鲁木齐", "新疆", 43.8256, 87.6168),
            city("威海", "山东省", 37.5131, 122.1204),
        ]),
        WeatherCityGroup(letter: "X", cities: [
            city("西安", "陕西省", 34.3416, 108.9398),
            city("厦门", "福建省", 24.4798, 118.0894),
            city("徐州", "江苏省", 34.2058, 117.2841),
            city("西宁", "青海省", 36.6171, 101.7782),
            city("香港", "特别行政区", 22.3193, 114.1694),
        ]),
        WeatherCityGroup(letter: "Y", cities: [
            city("烟台", "山东省", 37.4638, 121.4479),
            city("扬州", "江苏省", 32.3942, 119.4129),
            city("银川", "宁夏", 38.4872, 106.2309),
            city("宜昌", "湖北省", 30.6919, 111.2865),
        ]),
        WeatherCityGroup(letter: "Z", cities: [
            city("郑州", "河南省", 34.7466, 113.6253),
            city("珠海", "广东省", 22.2710, 113.5767),
            city("中山", "广东省", 22.5176, 113.3928),
            city("湛江", "广东省", 21.2707, 110.3594),
        ]),
    ]

    static var allCitiesFlat: [WeatherCity] {
        allGroups.flatMap(\.cities)
    }

    private static func city(_ name: String, _ region: String, _ lat: Double, _ lon: Double) -> WeatherCity {
        WeatherCity(name: name, region: region, latitude: lat, longitude: lon)
    }
}

// MARK: - 本地天气与城市存储

final class WeatherDataStore {
    static let shared = WeatherDataStore()

    static let didChangeNotification = Notification.Name("WeatherDataStoreDidChange")

    private let savedCitiesKey = "weatherSavedCities"
    private let activeCityIdKey = "weatherActiveCityId"
    private let cachedSnapshotsKey = "weatherCachedSnapshots"

    private init() {}

    func savedCities() -> [WeatherCity] {
        guard let data = UserDefaults.standard.data(forKey: savedCitiesKey),
              let decoded = try? JSONDecoder().decode([WeatherCity].self, from: data)
        else {
            return []
        }
        return decoded
    }

    func activeCity() -> WeatherCity? {
        let cities = savedCities()
        guard !cities.isEmpty else { return nil }
        if let activeId = UserDefaults.standard.string(forKey: activeCityIdKey),
           let matched = cities.first(where: { $0.id == activeId })
        {
            return matched
        }
        let first = cities[0]
        UserDefaults.standard.set(first.id, forKey: activeCityIdKey)
        return first
    }

    func setActiveCity(_ city: WeatherCity) {
        var cities = savedCities()
        if city.isCurrentLocation {
            cities.removeAll { $0.isCurrentLocation }
            cities.insert(city, at: 0)
        } else if let idx = cities.firstIndex(where: { $0.id == city.id || $0.name == city.name }) {
            cities[idx] = city
        } else {
            cities.append(city)
        }
        persistCities(cities)
        UserDefaults.standard.set(city.id, forKey: activeCityIdKey)
        notifyChanged()
    }

    func removeCity(id: String) {
        var cities = savedCities()
        guard cities.count > 1 else { return }
        cities.removeAll { $0.id == id }
        persistCities(cities)
        if UserDefaults.standard.string(forKey: activeCityIdKey) == id, let fallback = cities.first {
            UserDefaults.standard.set(fallback.id, forKey: activeCityIdKey)
        }
        notifyChanged()
    }

    func cachedSnapshot(for cityId: String) -> WeatherSnapshot? {
        loadSnapshotMap()[cityId]
    }

    func activeSnapshot() -> WeatherSnapshot? {
        guard let city = activeCity() else { return nil }
        return cachedSnapshot(for: city.id)
    }

    func saveSnapshot(_ snapshot: WeatherSnapshot) {
        var map = loadSnapshotMap()
        map[snapshot.city.id] = snapshot
        if let data = try? JSONEncoder().encode(map) {
            UserDefaults.standard.set(data, forKey: cachedSnapshotsKey)
        }
        notifyChanged()
    }

    private func loadSnapshotMap() -> [String: WeatherSnapshot] {
        guard let data = UserDefaults.standard.data(forKey: cachedSnapshotsKey),
              let decoded = try? JSONDecoder().decode([String: WeatherSnapshot].self, from: data)
        else {
            return [:]
        }
        return decoded
    }

    private func persistCities(_ cities: [WeatherCity]) {
        guard let data = try? JSONEncoder().encode(cities) else { return }
        UserDefaults.standard.set(data, forKey: savedCitiesKey)
    }

    private func notifyChanged() {
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: Self.didChangeNotification, object: nil)
        }
    }
}

// MARK: - 定位服务（CoreLocation + CLGeocoder）

enum WeatherLocationError: LocalizedError {
    case permissionDenied
    case failed(String)

    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "未开启定位权限，请在系统设置中允许「知行」获取位置，或手动选择城市。"
        case let .failed(msg):
            return msg
        }
    }
}

final class WeatherLocationManager: NSObject, CLLocationManagerDelegate {
    static let shared = WeatherLocationManager()

    private let manager = CLLocationManager()
    private let geocoder = CLGeocoder()
    private var pendingCompletions: [(Result<WeatherCity, WeatherLocationError>) -> Void] = []

    override private init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    var authorizationStatus: CLAuthorizationStatus {
        manager.authorizationStatus
    }

    func requestCurrentCity(completion: @escaping (Result<WeatherCity, WeatherLocationError>) -> Void) {
        pendingCompletions.append(completion)

        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        case .denied, .restricted:
            finishAll(with: .failure(.permissionDenied))
        @unknown default:
            finishAll(with: .failure(.failed("无法获取定位状态")))
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard !pendingCompletions.isEmpty else { return }
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        case .denied, .restricted:
            finishAll(with: .failure(.permissionDenied))
        default:
            break
        }
    }

    func locationManager(_: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else {
            finishAll(with: .failure(.failed("未获取到有效位置")))
            return
        }

        let locale = Locale(identifier: "zh_CN")
        geocoder.reverseGeocodeLocation(location, preferredLocale: locale) { [weak self] placemarks, _ in
            guard let self else { return }
            let placemark = placemarks?.first
            let rawCity = placemark?.locality ?? placemark?.administrativeArea ?? "当前位置"
            let cleanName = rawCity.replacingOccurrences(of: "市", with: "")
            let province = placemark?.administrativeArea ?? ""
            let subLocality = placemark?.subLocality ?? ""
            let regionParts = [province, subLocality].filter { !$0.isEmpty && $0 != rawCity }
            let region = regionParts.isEmpty ? rawCity : regionParts.joined(separator: " · ")

            let city = WeatherCity(
                name: cleanName.isEmpty ? rawCity : cleanName,
                region: region,
                latitude: location.coordinate.latitude,
                longitude: location.coordinate.longitude,
                isCurrentLocation: true
            )
            self.finishAll(with: .success(city))
        }
    }

    func locationManager(_: CLLocationManager, didFailWithError error: Error) {
        finishAll(with: .failure(.failed("定位失败：\(error.localizedDescription)")))
    }

    private func finishAll(with result: Result<WeatherCity, WeatherLocationError>) {
        let callbacks = pendingCompletions
        pendingCompletions.removeAll()
        DispatchQueue.main.async {
            for callback in callbacks {
                callback(result)
            }
        }
    }
}

// MARK: - Open-Meteo 天气、空气质量与城市搜索 API（免费免 Key）

final class WeatherAPIService {
    static let shared = WeatherAPIService()

    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 12
        config.timeoutIntervalForResource = 15
        session = URLSession(configuration: config)
    }

    /// 拉取指定城市的实时天气、24h 逐小时、7 天预报与空气质量
    func fetchWeather(
        for city: WeatherCity,
        completion: @escaping (Result<WeatherSnapshot, Error>) -> Void
    ) {
        let lat = String(format: "%.4f", city.latitude)
        let lon = String(format: "%.4f", city.longitude)

        let forecastURLString =
            "https://api.open-meteo.com/v1/forecast?latitude=\(lat)&longitude=\(lon)"
                + "&current=temperature_2m,relative_humidity_2m,apparent_temperature,dew_point_2m,surface_pressure,is_day,weather_code,wind_speed_10m,wind_direction_10m"
                + "&hourly=temperature_2m,precipitation_probability,weather_code,is_day,wind_speed_10m,visibility"
                + "&daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset,uv_index_max,precipitation_probability_max,precipitation_sum"
                + "&timezone=auto&forecast_days=7"

        let aqiURLString =
            "https://air-quality-api.open-meteo.com/v1/air-quality?latitude=\(lat)&longitude=\(lon)&current=us_aqi&timezone=auto"

        guard let forecastURL = URL(string: forecastURLString) else {
            DispatchQueue.main.async {
                completion(.failure(NSError(domain: "WeatherAPI", code: -1, userInfo: [NSLocalizedDescriptionKey: "天气接口地址无效"])))
            }
            return
        }

        let group = DispatchGroup()
        var forecastResponse: OpenMeteoForecastResponse?
        var forecastError: Error?
        var aqiValue: Int?

        group.enter()
        session.dataTask(with: forecastURL) { data, _, error in
            defer { group.leave() }
            if let error {
                forecastError = error
                return
            }
            guard let data else {
                forecastError = NSError(domain: "WeatherAPI", code: -2, userInfo: [NSLocalizedDescriptionKey: "天气服务无响应"])
                return
            }
            do {
                forecastResponse = try JSONDecoder().decode(OpenMeteoForecastResponse.self, from: data)
            } catch {
                forecastError = error
            }
        }.resume()

        if let aqiURL = URL(string: aqiURLString) {
            group.enter()
            session.dataTask(with: aqiURL) { data, _, _ in
                defer { group.leave() }
                if let data,
                   let parsed = try? JSONDecoder().decode(OpenMeteoAQIResponse.self, from: data)
                {
                    aqiValue = parsed.current?.usAqi.map { Int(round($0)) }
                }
            }.resume()
        }

        group.notify(queue: .main) {
            if let forecastResponse {
                let snapshot = self.mapToSnapshot(city: city, forecast: forecastResponse, aqi: aqiValue)
                WeatherDataStore.shared.saveSnapshot(snapshot)
                completion(.success(snapshot))
            } else {
                completion(.failure(forecastError ?? NSError(domain: "WeatherAPI", code: -3, userInfo: [NSLocalizedDescriptionKey: "获取天气失败，请稍后重试"])))
            }
        }
    }

    /// 搜索城市（本地内置城市即时匹配 + Open-Meteo 在线全球搜索）
    func searchCities(
        query: String,
        completion: @escaping ([WeatherCity]) -> Void
    ) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            completion([])
            return
        }

        let localMatches = WeatherCityCatalog.allCitiesFlat.filter {
            $0.name.localizedCaseInsensitiveContains(trimmed)
                || $0.region.localizedCaseInsensitiveContains(trimmed)
        }

        guard let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://geocoding-api.open-meteo.com/v1/search?name=\(encoded)&count=12&language=zh&format=json")
        else {
            completion(localMatches)
            return
        }

        session.dataTask(with: url) { data, _, _ in
            var merged = localMatches
            if let data,
               let resp = try? JSONDecoder().decode(OpenMeteoGeocodingResponse.self, from: data),
               let results = resp.results
            {
                for item in results {
                    let regionParts = [item.country, item.admin1].compactMap { $0 }.filter { !$0.isEmpty }
                    let region = regionParts.joined(separator: " · ")
                    let candidate = WeatherCity(
                        name: item.name,
                        region: region.isEmpty ? item.name : region,
                        latitude: item.latitude,
                        longitude: item.longitude
                    )
                    if !merged.contains(where: { $0.name == candidate.name && abs($0.latitude - candidate.latitude) < 0.2 }) {
                        merged.append(candidate)
                    }
                }
            }
            DispatchQueue.main.async {
                completion(merged)
            }
        }.resume()
    }

    // MARK: - 数据映射

    private func mapToSnapshot(
        city: WeatherCity,
        forecast: OpenMeteoForecastResponse,
        aqi: Int?
    ) -> WeatherSnapshot {
        let current = forecast.current
        let daily = forecast.daily
        let hourly = forecast.hourly

        let todayHigh = Int(round(daily.temperature2mMax.first ?? current.temperature2m))
        let todayLow = Int(round(daily.temperature2mMin.first ?? current.temperature2m))
        let todayUV = daily.uvIndexMax?.first ?? 0
        let sunrise = extractHHmm(daily.sunrise?.first) ?? "06:30"
        let sunset = extractHHmm(daily.sunset?.first) ?? "18:00"

        // 组装未来 24 小时逐小时预报
        let currentTimePrefix = String(current.time.prefix(13)) // yyyy-MM-ddTHH
        let startIndex = hourly.time.firstIndex(where: { $0.hasPrefix(currentTimePrefix) }) ?? 0
        let endIndex = min(hourly.time.count, startIndex + 24)
        var hourlyItems: [WeatherHourlyItem] = []

        if startIndex < endIndex {
            for idx in startIndex ..< endIndex {
                let rawTime = hourly.time[idx]
                let label: String
                if idx == startIndex {
                    label = "现在"
                } else {
                    let hourPart = rawTime.count >= 13 ? String(rawTime.dropFirst(11).prefix(2)) : "--"
                    label = "\(hourPart)时"
                }
                let code = idx < hourly.weatherCode.count ? hourly.weatherCode[idx] : current.weatherCode
                let isDay = idx < (hourly.isDay?.count ?? 0) ? ((hourly.isDay?[idx] ?? 1) == 1) : (current.isDay == 1)
                let temp = idx < hourly.temperature2m.count ? Int(round(hourly.temperature2m[idx])) : Int(round(current.temperature2m))
                let precip = idx < (hourly.precipitationProbability?.count ?? 0) ? (hourly.precipitationProbability?[idx] ?? 0) : 0
                let wind = idx < (hourly.windSpeed10m?.count ?? 0) ? (hourly.windSpeed10m?[idx] ?? current.windSpeed10m) : current.windSpeed10m

                hourlyItems.append(
                    WeatherHourlyItem(
                        timeText: label,
                        weatherCode: code,
                        isDay: isDay,
                        temperature: temp,
                        precipitationProbability: precip,
                        windSpeedKmh: wind
                    )
                )
            }
        }

        // 组装未来 7 天预报
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let weekdayFormatter = DateFormatter()
        weekdayFormatter.locale = Locale(identifier: "zh_CN")
        weekdayFormatter.dateFormat = "EEE"

        var dailyItems: [WeatherDailyItem] = []
        for idx in 0 ..< daily.time.count {
            let dateStr = daily.time[idx]
            let label: String
            if idx == 0 {
                label = "今天"
            } else if idx == 1 {
                label = "明天"
            } else if let dt = dateFormatter.date(from: dateStr) {
                label = weekdayFormatter.string(from: dt)
            } else {
                label = String(dateStr.suffix(5))
            }

            let code = idx < daily.weatherCode.count ? daily.weatherCode[idx] : current.weatherCode
            let minT = idx < daily.temperature2mMin.count ? Int(round(daily.temperature2mMin[idx])) : todayLow
            let maxT = idx < daily.temperature2mMax.count ? Int(round(daily.temperature2mMax[idx])) : todayHigh
            let precip = idx < (daily.precipitationProbabilityMax?.count ?? 0) ? (daily.precipitationProbabilityMax?[idx] ?? 0) : 0

            dailyItems.append(
                WeatherDailyItem(
                    dateString: dateStr,
                    dayLabel: label,
                    weatherCode: code,
                    minTemp: minT,
                    maxTemp: maxT,
                    precipitationProbability: precip
                )
            )
        }

        let todayPrecip = daily.precipitationSum?.first ?? 0
        let tomorrowPrecip = (daily.precipitationSum?.count ?? 0) > 1 ? (daily.precipitationSum?[1] ?? 0) : 0
        let currentVisibility: Double? = (startIndex < (hourly.visibility?.count ?? 0)) ? hourly.visibility?[startIndex] : nil

        return WeatherSnapshot(
            city: city,
            temperature: Int(round(current.temperature2m)),
            apparentTemperature: Int(round(current.apparentTemperature)),
            highTemp: todayHigh,
            lowTemp: todayLow,
            weatherCode: current.weatherCode,
            isDay: current.isDay == 1,
            humidity: current.relativeHumidity2m,
            dewPoint: current.dewPoint2m.map { Int(round($0)) },
            windSpeedKmh: current.windSpeed10m,
            windDirectionDegrees: current.windDirection10m,
            uvIndex: todayUV,
            surfacePressureHpa: current.surfacePressure.map { Int(round($0)) },
            visibilityMeters: currentVisibility,
            todayPrecipitationMm: todayPrecip,
            tomorrowPrecipitationMm: tomorrowPrecip,
            sunrise: sunrise,
            sunset: sunset,
            aqi: aqi,
            hourly: hourlyItems,
            daily: dailyItems,
            updatedAt: Date()
        )
    }

    private func extractHHmm(_ isoString: String?) -> String? {
        guard let isoString, isoString.count >= 16 else { return nil }
        return String(isoString.dropFirst(11).prefix(5))
    }
}

// MARK: - Open-Meteo 响应解码模型

private struct OpenMeteoForecastResponse: Decodable {
    struct Current: Decodable {
        let time: String
        let temperature2m: Double
        let relativeHumidity2m: Int
        let apparentTemperature: Double
        let dewPoint2m: Double?
        let surfacePressure: Double?
        let isDay: Int
        let weatherCode: Int
        let windSpeed10m: Double
        let windDirection10m: Double

        enum CodingKeys: String, CodingKey {
            case time
            case temperature2m = "temperature_2m"
            case relativeHumidity2m = "relative_humidity_2m"
            case apparentTemperature = "apparent_temperature"
            case dewPoint2m = "dew_point_2m"
            case surfacePressure = "surface_pressure"
            case isDay = "is_day"
            case weatherCode = "weather_code"
            case windSpeed10m = "wind_speed_10m"
            case windDirection10m = "wind_direction_10m"
        }
    }

    struct Hourly: Decodable {
        let time: [String]
        let temperature2m: [Double]
        let precipitationProbability: [Int]?
        let weatherCode: [Int]
        let isDay: [Int]?
        let windSpeed10m: [Double]?
        let visibility: [Double]?

        enum CodingKeys: String, CodingKey {
            case time
            case temperature2m = "temperature_2m"
            case precipitationProbability = "precipitation_probability"
            case weatherCode = "weather_code"
            case isDay = "is_day"
            case windSpeed10m = "wind_speed_10m"
            case visibility
        }
    }

    struct Daily: Decodable {
        let time: [String]
        let weatherCode: [Int]
        let temperature2mMax: [Double]
        let temperature2mMin: [Double]
        let sunrise: [String]?
        let sunset: [String]?
        let uvIndexMax: [Double]?
        let precipitationProbabilityMax: [Int]?
        let precipitationSum: [Double]?

        enum CodingKeys: String, CodingKey {
            case time
            case weatherCode = "weather_code"
            case temperature2mMax = "temperature_2m_max"
            case temperature2mMin = "temperature_2m_min"
            case sunrise
            case sunset
            case uvIndexMax = "uv_index_max"
            case precipitationProbabilityMax = "precipitation_probability_max"
            case precipitationSum = "precipitation_sum"
        }
    }

    let current: Current
    let hourly: Hourly
    let daily: Daily
}

private struct OpenMeteoAQIResponse: Decodable {
    struct Current: Decodable {
        let usAqi: Double?

        enum CodingKeys: String, CodingKey {
            case usAqi = "us_aqi"
        }
    }

    let current: Current?
}

private struct OpenMeteoGeocodingResponse: Decodable {
    struct ResultItem: Decodable {
        let name: String
        let latitude: Double
        let longitude: Double
        let country: String?
        let admin1: String?
    }

    let results: [ResultItem]?
}
