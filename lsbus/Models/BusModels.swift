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
    let sendTime: String
    let coordinate: GeoCoordinate?
    /// `0` = stopped at station, `1` = departed and heading to next station.
    let leaveOrStop: Int
    /// `1` = departed from origin and actively in service; `0` / `2` = not yet departed (scheduled/pending).
    let departureState: Int
    let forecastInfo: String
    let isLastBus: Bool

    init(
        id: String,
        name: String,
        stationId: String,
        stationName: String,
        arriveTime: String,
        sendTime: String = "",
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
        self.sendTime = sendTime
        self.coordinate = coordinate
        self.leaveOrStop = leaveOrStop
        self.departureState = departureState
        self.forecastInfo = forecastInfo
        self.isLastBus = isLastBus
    }

    /// Only `departureState == 1` indicates an actively departed in-service bus.
    var isDeparted: Bool {
        departureState == 1
    }

    /// Extracts the time portion from strings like "2026-12-10 12:34:56".
    var displayTime: String {
        let parts = arriveTime.split(separator: " ")
        if parts.count >= 2 {
            return String(parts[1])
        }
        return arriveTime
    }

    /// Extracts `"HH:mm"` scheduled departure time for un-departed (`departureState != 1`) buses.
    var pendingDepartureTime: String {
        guard !isDeparted else { return "" }
        for raw in [sendTime, arriveTime] {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let parts = trimmed.split(whereSeparator: { $0.isWhitespace })
            let timePart = parts.count >= 2 ? String(parts[1]) : trimmed
            if let minutes = Self.parseMinutesFromMidnight(timePart) {
                return String(format: "%02d:%02d", minutes / 60, minutes % 60)
            }
        }
        if let range = forecastInfo.range(of: #"\d{1,2}:\d{2}"#, options: .regularExpression) {
            let candidate = String(forecastInfo[range])
            if let minutes = Self.parseMinutesFromMidnight(candidate) {
                return String(format: "%02d:%02d", minutes / 60, minutes % 60)
            }
        }
        return ""
    }

    var pendingDepartureMinutes: Int? {
        Self.parseMinutesFromMidnight(pendingDepartureTime)
    }

    private static func parseMinutesFromMidnight(_ timeStr: String) -> Int? {
        let parts = timeStr.split(separator: ":")
        guard parts.count >= 2,
              let h = Int(parts[0]),
              let m = Int(parts[1]),
              (0..<24).contains(h),
              (0..<60).contains(m) else {
            return nil
        }
        return h * 60 + m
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

    static func formatDuration(_ minutes: Int, compact: Bool) -> String {
        let safe = max(1, minutes)
        if safe >= 60 {
            let h = safe / 60
            let m = safe % 60
            let body = m > 0 ? "\(h)小时\(m)分" : "\(h)小时"
            return compact ? "约\(body)" : "约 \(body)"
        }
        return compact ? "约\(safe)分" : "约 \(safe) 分钟"
    }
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

    /// Differentiating subtitle (e.g. `"经 S7幸庄站·万达广场"`) when multiple segments share the same `name` (loop routes).
    func directionSubtitle(in allSegments: [BusSegment]) -> String? {
        let duplicates = allSegments.filter { $0.name == name }
        guard duplicates.count > 1 else { return nil }

        if stations.count > 2 {
            for k in 1..<(stations.count - 1) {
                let candidate = stations[k].name
                guard !candidate.isEmpty else { continue }
                let isUnique = duplicates.allSatisfy { other in
                    if other.id == id { return true }
                    let otherName = k < other.stations.count ? other.stations[k].name : ""
                    return otherName != candidate
                }
                if isUnique {
                    return "经 \(candidate)"
                }
            }
        }
        if let idx = duplicates.firstIndex(where: { $0.id == id }) {
            return "方向 \(idx + 1)"
        }
        return nil
    }

    /// Estimates the next approaching bus (stops remaining and minutes) for `stations[targetIndex]`.
    func nextBusEstimate(forStationAt targetIndex: Int, now: Date = Date()) -> NextBusEstimate {
        guard targetIndex >= 0, targetIndex < stations.count else { return .noBus }

        var bestCandidate: (car: BusCar, carIndex: Int, stopsAway: Int)?

        for car in cars where car.isDeparted {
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
            let travel = estimateRoadTravel(
                fromStationIndex: best.carIndex,
                toStationIndex: targetIndex,
                carCoordinate: best.car.leaveOrStop == 1 ? best.car.coordinate : nil
            )
            let isArrivingSoon = best.stopsAway == 1 && best.car.leaveOrStop == 1 && (travel.roadMeters == nil || travel.roadMeters! < 350)
            return .approaching(
                stopsAway: best.stopsAway,
                estimatedMinutes: isArrivingSoon ? 1 : travel.travelMinutes,
                isArrivingSoon: isArrivingSoon,
                carName: best.car.name
            )
        }

        // No active bus ahead of target station: check realtime pending-departure cars & planned timetable
        let pendingDep = nextPendingCarDeparture(forStationAt: targetIndex, now: now)
        let plannedDep = nextPlannedDeparture(after: now)
        let chosen: (timeString: String, waitMinutes: Int, startIndex: Int)?
        if let pendingDep, let plannedDep {
            chosen = pendingDep.waitMinutes <= plannedDep.waitMinutes
                ? pendingDep
                : (plannedDep.timeString, plannedDep.waitMinutes, 0)
        } else if let pendingDep {
            chosen = pendingDep
        } else if let plannedDep {
            chosen = (plannedDep.timeString, plannedDep.waitMinutes, 0)
        } else {
            chosen = nil
        }

        if let chosen {
            let stopsFromStart = targetIndex - chosen.startIndex
            let travelMinutes = stopsFromStart == 0
                ? 0
                : estimateRoadTravel(fromStationIndex: chosen.startIndex, toStationIndex: targetIndex, carCoordinate: nil).travelMinutes
            return .scheduled(
                departureTime: chosen.timeString,
                stopsFromStart: stopsFromStart,
                estimatedMinutes: max(1, chosen.waitMinutes + travelMinutes)
            )
        }

        return .noBus
    }

    private func nextPendingCarDeparture(
        forStationAt targetIndex: Int,
        now: Date
    ) -> (timeString: String, waitMinutes: Int, startIndex: Int)? {
        let nowMin = Self.shanghaiMinutesFromMidnight(for: now)
        var best: (timeString: String, waitMinutes: Int, startIndex: Int)?

        for car in cars where !car.isDeparted {
            guard let depMin = car.pendingDepartureMinutes, depMin >= nowMin - 1 else { continue }
            guard let carIndex = stations.firstIndex(where: { $0.id == car.stationId }),
                  carIndex <= targetIndex else {
                continue
            }
            let waitMinutes = max(0, depMin - nowMin)
            if best == nil || waitMinutes < best!.waitMinutes {
                best = (car.pendingDepartureTime, waitMinutes, carIndex)
            }
        }
        return best
    }

    /// Adaptive cruising speed in m/min based on stop-to-stop road spacing.
    /// Dense urban legs (<= 1.5km) ~25 km/h; long suburban/express legs (>= 6km) ~47 km/h.
    private static func estimateLegSpeedMetersPerMin(_ fullLegRoadMeters: Double) -> Double {
        if fullLegRoadMeters <= 1500 { return 420.0 }
        if fullLegRoadMeters >= 6000 { return 780.0 }
        let ratio = (fullLegRoadMeters - 1500.0) / 4500.0
        return 420.0 + ratio * 360.0
    }

    /// Estimates remaining road distance (~1.25x Haversine) and adaptive travel minutes along stations.
    private func estimateRoadTravel(
        fromStationIndex startIdx: Int,
        toStationIndex endIdx: Int,
        carCoordinate: GeoCoordinate?
    ) -> (roadMeters: Double?, travelMinutes: Int) {
        let totalLegs = endIdx - startIdx
        guard startIdx < endIdx, startIdx >= 0, endIdx < stations.count else {
            return (nil, max(1, totalLegs * 2))
        }

        var totalStraightMeters = 0.0
        var totalRunningMinutes = 0.0
        var validLegs = 0

        for idx in startIdx..<endIdx {
            guard let fromCoord = stations[idx].coordinate, fromCoord.isValid,
                  let toCoord = stations[idx + 1].coordinate, toCoord.isValid else {
                continue
            }

            let fullLeg = fromCoord.distance(to: toCoord)
            let remainingStraight: Double
            if idx == startIdx, let carCoord = carCoordinate, carCoord.isValid {
                let carToNext = carCoord.distance(to: toCoord)
                // Clamp to avoid GPS jitter inflating remaining distance
                remainingStraight = min(carToNext, fullLeg)
            } else {
                remainingStraight = fullLeg
            }

            let fullLegRoad = fullLeg * 1.25
            let legRoad = remainingStraight * 1.25
            let speed = Self.estimateLegSpeedMetersPerMin(fullLegRoad)
            totalStraightMeters += remainingStraight
            totalRunningMinutes += legRoad / speed
            validLegs += 1
        }

        guard validLegs > 0 else {
            return (nil, max(1, totalLegs * 2))
        }
        // If some intermediate coordinates were missing, scale proportionally
        let scale = Double(totalLegs) / Double(validLegs)
        let roadMeters = totalStraightMeters * scale * 1.25
        let dwellMinutes = Double(max(0, totalLegs - 1)) * 0.35
        let travelMinutes = max(1, Int((totalRunningMinutes * scale + dwellMinutes).rounded()))
        return (roadMeters, travelMinutes)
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
    let SendTime: String?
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
