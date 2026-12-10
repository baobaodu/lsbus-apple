import Foundation

// MARK: - Domain Models

struct BusLine: Identifiable, Hashable, Sendable {
    let code: String
    let name: String
    let routeId: String
    let stationId1: String
    let stationId2: String

    var id: String { code }

    static let presets: [BusLine] = [
        BusLine(
            code: "line230",
            name: "230路",
            routeId: "203001",
            stationId1: "2016",
            stationId2: "166"
        ),
        BusLine(
            code: "line225",
            name: "225路",
            routeId: "202501",
            stationId1: "2016",
            stationId2: "166"
        ),
        BusLine(
            code: "lineNanLin",
            name: "南林大快线",
            routeId: "603201",
            stationId1: "84210430080027015000",
            stationId2: "08210430080106370000"
        ),
        BusLine(
            code: "line106",
            name: "106路",
            routeId: "100601",
            stationId1: "57201129075811296000", // 秋湖嘉苑
            stationId2: "289"                   // 城南站
        )
    ]

    static let importantStationNames: Set<String> = [
        "市民之家", "康居路", "农科站", "金谷佳苑", "秀园西苑", "水岸康城东"
    ]
}

struct BusStation: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
}

struct BusCar: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let stationId: String
    let stationName: String
    let arriveTime: String

    /// Extracts the time portion from strings like "2026-12-10 12:34:56".
    var displayTime: String {
        let parts = arriveTime.split(separator: " ")
        if parts.count >= 2 {
            return String(parts[1])
        }
        return arriveTime
    }
}

struct BusSegment: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let stations: [BusStation]
    var cars: [BusCar] = []
    var firstLastTimeStr: String = ""

    func cars(for stationId: String) -> [BusCar] {
        cars.filter { $0.stationId == stationId }
    }
}

struct RealtimeStationPayload: Sendable {
    let stationId: String
    let serverTime: Date?
    let firstLastShiftInfo: String
    let cars: [BusCar]
}

// MARK: - API Response DTOs

/// Decodes JSON values that may be represented as either a String or a Number.
struct LosslessString: Decodable, Hashable, Sendable {
    let value: String

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let stringVal = try? container.decode(String.self) {
            self.value = stringVal
        } else if let intVal = try? container.decode(Int64.self) {
            self.value = String(intVal)
        } else if let doubleVal = try? container.decode(Double.self) {
            self.value = String(doubleVal)
        } else {
            throw DecodingError.typeMismatch(
                String.self,
                DecodingError.Context(
                    codingPath: decoder.codingPath,
                    debugDescription: "Expected String or numeric value"
                )
            )
        }
    }
}

struct RouteStatResponseDTO: Decodable {
    let result: [RouteStatDTO]
}

struct RouteStatDTO: Decodable {
    let SegmentList: [SegmentDTO]
}

struct SegmentDTO: Decodable {
    let SegmentID: LosslessString
    let SegmentName: String
    let StationList: [StationDTO]
}

struct StationDTO: Decodable {
    let StationID: LosslessString
    let StationName: String
}

struct RealtimeResponseDTO: Decodable {
    let result: [RealtimeResultDTO]
}

struct RealtimeResultDTO: Decodable {
    let StationID: LosslessString
    let ServerTime: String?
    let FirtLastShiftInfo: String?
    let RealtimeInfoList: [RealtimeBusDTO]?
}

struct RealtimeBusDTO: Decodable {
    let BusID: LosslessString
    let BusName: String
    let StationID: LosslessString
    let ArriveStaName: String?
    let ArriveTime: String?
}
