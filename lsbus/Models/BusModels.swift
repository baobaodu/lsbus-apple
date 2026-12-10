import Foundation

// MARK: - Domain Models

struct BusLine: Identifiable, Hashable, Codable, Sendable {
    let code: String
    let name: String
    let routeId: String
    let stationId1: String?
    let stationId2: String?

    var id: String { code }

    init(
        code: String,
        name: String,
        routeId: String,
        stationId1: String? = nil,
        stationId2: String? = nil
    ) {
        self.code = code
        self.name = name
        self.routeId = routeId
        self.stationId1 = stationId1
        self.stationId2 = stationId2
    }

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

struct GeoCoordinate: Hashable, Sendable {
    let latitude: Double
    let longitude: Double

    /// Validates coordinates are within the greater Nanjing/Lishui area.
    var isValid: Bool {
        longitude > 117.0 && longitude < 120.0 && latitude > 30.0 && latitude < 33.0
    }

    /// Great-circle distance in meters using the Haversine formula.
    func distance(to other: GeoCoordinate) -> Double {
        let earthRadius = 6_371_000.0
        let dLat = (other.latitude - latitude) * .pi / 180.0
        let dLon = (other.longitude - longitude) * .pi / 180.0
        let lat1 = latitude * .pi / 180.0
        let lat2 = other.latitude * .pi / 180.0

        let a = sin(dLat / 2) * sin(dLat / 2)
            + cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2)
        let c = 2 * atan2(sqrt(a), sqrt(max(0, 1 - a)))
        return earthRadius * c
    }
}

struct BusStation: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let coordinate: GeoCoordinate?

    init(id: String, name: String, coordinate: GeoCoordinate? = nil) {
        self.id = id
        self.name = name
        self.coordinate = coordinate
    }
}

struct BusCar: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let stationId: String
    let stationName: String
    let arriveTime: String
    let coordinate: GeoCoordinate?
    /// `0` = stopped at station, `1` = departed and heading to next station.
    let leaveOrStop: Int
    /// `1` = departed from origin, `0` = not yet departed.
    let departureState: Int
    let forecastInfo: String
    let isLastBus: Bool

    init(
        id: String,
        name: String,
        stationId: String,
        stationName: String,
        arriveTime: String,
        coordinate: GeoCoordinate? = nil,
        leaveOrStop: Int = 1,
        departureState: Int = 1,
        forecastInfo: String = "",
        isLastBus: Bool = false
    ) {
        self.id = id
        self.name = name
        self.stationId = stationId
        self.stationName = stationName
        self.arriveTime = arriveTime
        self.coordinate = coordinate
        self.leaveOrStop = leaveOrStop
        self.departureState = departureState
        self.forecastInfo = forecastInfo
        self.isLastBus = isLastBus
    }

    /// Extracts the time portion from strings like "2026-12-10 12:34:56".
    var displayTime: String {
        let parts = arriveTime.split(separator: " ")
        if parts.count >= 2 {
            return String(parts[1])
        }
        return arriveTime
    }
}

struct PlannedDeparture: Identifiable, Hashable, Sendable {
    let time: String
    let memo: String

    var id: String { "\(time)|\(memo)" }

    /// Minutes from midnight (`0...1439`), if `time` is in `"HH:mm"` format.
    nonisolated var minutesFromMidnight: Int? {
        let parts = time.split(separator: ":")
        guard parts.count >= 2,
              let h = Int(parts[0]),
              let m = Int(parts[1]),
              (0..<24).contains(h),
              (0..<60).contains(m) else {
            return nil
        }
        return h * 60 + m
    }

    var formattedTime: String {
        guard let total = minutesFromMidnight else { return time }
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}

enum NextBusEstimate: Hashable, Sendable {
    case arrived(carName: String)
    case approaching(stopsAway: Int, estimatedMinutes: Int, isArrivingSoon: Bool, carName: String)
    case scheduled(departureTime: String, stopsFromStart: Int, estimatedMinutes: Int)
    case noBus
}

struct BusSegment: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let stations: [BusStation]
    var cars: [BusCar] = []
    var firstLastTimeStr: String = ""
    /// Planned departures for today from `Query_LinemomentDisplan`.
    var plannedDepartures: [PlannedDeparture] = []

    func cars(for stationId: String) -> [BusCar] {
        cars.filter { $0.stationId == stationId }
    }

    /// Estimates the next approaching bus (stops remaining and minutes) for `stations[targetIndex]`.
    func nextBusEstimate(forStationAt targetIndex: Int, now: Date = Date()) -> NextBusEstimate {
        guard targetIndex >= 0, targetIndex < stations.count else { return .noBus }

        var bestCandidate: (car: BusCar, carIndex: Int, stopsAway: Int)?

        for car in cars where car.departureState != 0 {
            guard let carIndex = stations.firstIndex(where: { $0.id == car.stationId }) else {
                continue
            }

            if carIndex == targetIndex {
                if car.leaveOrStop == 0 {
                    return .arrived(carName: car.name)
                }
                // Already left this station; skip
                continue
            }

            if carIndex < targetIndex {
                let stopsAway = targetIndex - carIndex
                if bestCandidate == nil || stopsAway < bestCandidate!.stopsAway {
                    bestCandidate = (car, carIndex, stopsAway)
                }
            }
        }

        if let best = bestCandidate {
            let roadMeters = estimateRoadDistanceMeters(
                fromStationIndex: best.carIndex,
                toStationIndex: targetIndex,
                carCoordinate: best.car.leaveOrStop == 1 ? best.car.coordinate : nil
            )
            let minutes = estimateTravelMinutes(stopsAway: best.stopsAway, roadMeters: roadMeters)
            let isArrivingSoon = best.stopsAway == 1 && best.car.leaveOrStop == 1 && (roadMeters == nil || roadMeters! < 350)
            return .approaching(
                stopsAway: best.stopsAway,
                estimatedMinutes: isArrivingSoon ? 1 : minutes,
                isArrivingSoon: isArrivingSoon,
                carName: best.car.name
            )
        }

        // No active bus ahead of target station: check today's planned departures
        if let nextDep = nextPlannedDeparture(after: now) {
            let roadMeters = estimateRoadDistanceMeters(
                fromStationIndex: 0,
                toStationIndex: targetIndex,
                carCoordinate: nil
            )
            let travelMinutes = targetIndex == 0 ? 0 : estimateTravelMinutes(stopsAway: targetIndex, roadMeters: roadMeters)
            return .scheduled(
                departureTime: nextDep.timeString,
                stopsFromStart: targetIndex,
                estimatedMinutes: max(1, nextDep.waitMinutes + travelMinutes)
            )
        }

        return .noBus
    }

    /// Estimates road distance in meters (~1.25x straight-line Haversine) along stations.
    private func estimateRoadDistanceMeters(
        fromStationIndex startIdx: Int,
        toStationIndex endIdx: Int,
        carCoordinate: GeoCoordinate?
    ) -> Double? {
        guard startIdx < endIdx, startIdx >= 0, endIdx < stations.count else { return nil }

        var totalStraightMeters = 0.0
        var validLegs = 0
        let totalLegs = endIdx - startIdx

        for idx in startIdx..<endIdx {
            guard let fromCoord = stations[idx].coordinate, fromCoord.isValid,
                  let toCoord = stations[idx + 1].coordinate, toCoord.isValid else {
                continue
            }

            let fullLeg = fromCoord.distance(to: toCoord)
            if idx == startIdx, let carCoord = carCoordinate, carCoord.isValid {
                let carToNext = carCoord.distance(to: toCoord)
                // Clamp to avoid GPS jitter inflating remaining distance
                totalStraightMeters += min(carToNext, fullLeg)
            } else {
                totalStraightMeters += fullLeg
            }
            validLegs += 1
        }

        guard validLegs > 0 else { return nil }
        // If some intermediate coordinates were missing, scale proportionally
        let extrapolated = totalStraightMeters * Double(totalLegs) / Double(validLegs)
        return extrapolated * 1.25
    }

    /// Converts remaining stops & road distance to realistic suburban/urban bus minutes.
    private func estimateTravelMinutes(stopsAway: Int, roadMeters: Double?) -> Int {
        guard stopsAway > 0 else { return 1 }
        if let roadMeters, roadMeters > 0 {
            // ~25 km/h (~420 m/min) average running speed + ~21s dwell per intermediate stop
            let runningMinutes = roadMeters / 420.0
            let dwellMinutes = Double(max(0, stopsAway - 1)) * 0.35
            return max(1, Int((runningMinutes + dwellMinutes).rounded()))
        }
        return max(1, stopsAway * 2)
    }

    /// Index of the next upcoming planned departure after `now`, if any.
    func nextPlannedDepartureIndex(after now: Date = Date()) -> Int? {
        guard !plannedDepartures.isEmpty else { return nil }
        let nowTotalMinutes = Self.shanghaiMinutesFromMidnight(for: now)
        return plannedDepartures.firstIndex { dep in
            guard let depMin = dep.minutesFromMidnight else { return false }
            return depMin > nowTotalMinutes
        }
    }

    func nextPlannedDeparture(after now: Date = Date()) -> (timeString: String, waitMinutes: Int)? {
        guard let index = nextPlannedDepartureIndex(after: now),
              let depMin = plannedDepartures[index].minutesFromMidnight else {
            return nil
        }
        let nowMin = Self.shanghaiMinutesFromMidnight(for: now)
        return (plannedDepartures[index].formattedTime, depMin - nowMin)
    }

    static func shanghaiMinutesFromMidnight(for date: Date) -> Int {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        return cal.component(.hour, from: date) * 60 + cal.component(.minute, from: date)
    }
}

struct BusRouteCatalogItem: Identifiable, Hashable, Sendable {
    let routeId: String
    let name: String

    var id: String { routeId }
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

struct PositionDTO: Decodable {
    let Longitude: Double?
    let Latitude: Double?

    var geoCoordinate: GeoCoordinate? {
        guard let lat = Latitude, let lon = Longitude else { return nil }
        let coord = GeoCoordinate(latitude: lat, longitude: lon)
        return coord.isValid ? coord : nil
    }
}

struct StationDTO: Decodable {
    let StationID: LosslessString
    let StationName: String
    let StationPostion: PositionDTO?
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
    let BusPostion: PositionDTO?
    let LeaveOrStop: LosslessString?
    let DepartureState: LosslessString?
    let ForeCastInfo1: String?
    let ISLast: LosslessString?
}

struct DisplanResponseDTO: Decodable {
    let result: DisplanResultDTO?
}

struct DisplanResultDTO: Decodable {
    let SegupmID: LosslessString?
    let SegdownmID: LosslessString?
    let SegupmList: [DisplanItemDTO]?
    let SegdownmList: [DisplanItemDTO]?
}

struct AllRouteResponseDTO: Decodable {
    let result: AllRouteResultDTO?
}

struct AllRouteResultDTO: Decodable {
    let RouteList: [AllRouteItemDTO]?
}

struct AllRouteItemDTO: Decodable {
    let RouteID: LosslessString
    let RouteName: String
}

struct DisplanItemDTO: Decodable {
    let SendTime: String?
    let Memo: String?
}
