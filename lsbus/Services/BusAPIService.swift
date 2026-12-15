import Foundation

enum BusAPIError: LocalizedError {
    case invalidURL
    case invalidResponse
    case httpError(statusCode: Int)
    case emptyResult

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "请求地址无效"
        case .invalidResponse:
            return "服务器响应格式异常"
        case .httpError(let statusCode):
            return "网络请求失败 (HTTP \(statusCode))"
        case .emptyResult:
            return "未获取到线路或车辆数据"
        }
    }
}

nonisolated protocol BusAPIServiceProtocol: Sendable {
    func fetchAllRoutes() async throws -> [BusRouteCatalogItem]
    func fetchRouteSegments(routeId: String) async throws -> [BusSegment]
    func fetchRealtimeCars(routeId: String, stationId: String) async throws -> RealtimeStationPayload
    func fetchPlannedDepartures(routeId: String) async throws -> [String: [PlannedDeparture]]
}

nonisolated final class BusAPIService: BusAPIServiceProtocol, @unchecked Sendable {
    private let session: URLSession

    private static let proxyBaseURL = "https://www.njlsgj.com/mobile/service/httpget"
    private static let allRoutesURLTemplate = "https://www.njlsgj.com/BusService/Query_AllRouteData/?timeStamp=%@&Random=%d&SignKey=%@"
    private static let stationURLTemplate = "https://www.njlsgj.com/BusService/Query_RouteStatData/?RouteID=%@&timeStamp=%@&Random=%d&SignKey=%@"
    private static let carURLTemplate = "https://www.njlsgj.com/BusService/Query_ByStationIDReturnAll/?RouteID=%@&IsmainsubCombine=1&StationID=%@&timeStamp=%@&Random=%d&SignKey=%@"
    private static let displanURLTemplate = "https://www.njlsgj.com/BusService/Query_LinemomentDisplan/?RouteID=%@&timeStamp=%@&Random=%d&SignKey=%@"

    private static let serverDateFormatters: [DateFormatter] = {
        let formats = ["yyyy-MM-dd HH:mm:ss", "yyyy/MM/dd HH:mm:ss", "yyyy-MM-dd'T'HH:mm:ss"]
        return formats.map { fmt in
            let formatter = DateFormatter()
            formatter.dateFormat = fmt
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
            return formatter
        }
    }()

    init(session: URLSession = .shared) {
        self.session = session
    }

    func fetchAllRoutes() async throws -> [BusRouteCatalogItem] {
        let now = Date()
        let sign = BusCrypto.makeSignPart(date: now)
        let serviceURL = String(
            format: Self.allRoutesURLTemplate,
            sign.timestamp,
            sign.random,
            sign.signKey
        )

        let data = try await postProxy(serviceURL: serviceURL, now: now)
        let decoded = try JSONDecoder().decode(AllRouteResponseDTO.self, from: data)
        let rawList = decoded.result?.RouteList ?? []
        guard !rawList.isEmpty else {
            throw BusAPIError.emptyResult
        }

        var seen = Set<String>()
        var items: [BusRouteCatalogItem] = []
        for dto in rawList {
            let trimmedId = dto.RouteID.value.trimmingCharacters(in: .whitespacesAndNewlines)
            let trimmedName = dto.RouteName.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedId.isEmpty, !trimmedName.isEmpty else { continue }
            let fullRouteId = trimmedId.count <= 4 ? "\(trimmedId)01" : trimmedId
            guard seen.insert(fullRouteId).inserted else { continue }
            items.append(BusRouteCatalogItem(routeId: fullRouteId, name: trimmedName))
        }

        return items.sorted { lhs, rhs in
            lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
    }

    func fetchRouteSegments(routeId: String) async throws -> [BusSegment] {
        let now = Date()
        let sign = BusCrypto.makeSignPart(date: now)
        let encryptedRouteId = BusCrypto.encryptCode(routeId, date: now)

        let serviceURL = String(
            format: Self.stationURLTemplate,
            encryptedRouteId,
            sign.timestamp,
            sign.random,
            sign.signKey
        )

        let data = try await postProxy(serviceURL: serviceURL, now: now)
        let decoded = try JSONDecoder().decode(RouteStatResponseDTO.self, from: data)
        guard let route = decoded.result.first else {
            throw BusAPIError.emptyResult
        }

        return route.SegmentList.map { seg in
            BusSegment(
                id: seg.SegmentID.value,
                name: seg.SegmentName,
                stations: seg.StationList.map { st in
                    BusStation(
                        id: st.StationID.value,
                        name: st.StationName,
                        coordinate: st.StationPostion?.geoCoordinate
                    )
                }
            )
        }
    }

    func fetchRealtimeCars(routeId: String, stationId: String) async throws -> RealtimeStationPayload {
        let now = Date()
        let sign = BusCrypto.makeSignPart(date: now)
        let encryptedRouteId = BusCrypto.encryptCode(routeId, date: now)
        let encryptedStationId = BusCrypto.encryptCode(stationId, date: now)

        let serviceURL = String(
            format: Self.carURLTemplate,
            encryptedRouteId,
            encryptedStationId,
            sign.timestamp,
            sign.random,
            sign.signKey
        )

        let data = try await postProxy(serviceURL: serviceURL, now: now)
        let decoded = try JSONDecoder().decode(RealtimeResponseDTO.self, from: data)
        guard let realtime = decoded.result.first else {
            throw BusAPIError.emptyResult
        }

        let cars = (realtime.RealtimeInfoList ?? []).map { bus in
            BusCar(
                id: bus.BusID.value,
                name: bus.BusName,
                stationId: bus.StationID.value,
                stationName: bus.ArriveStaName ?? "",
                arriveTime: bus.ArriveTime ?? "",
                sendTime: bus.SendTime?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
                coordinate: bus.BusPostion?.geoCoordinate,
                leaveOrStop: Int(bus.LeaveOrStop?.value ?? "") ?? 1,
                departureState: Int(bus.DepartureState?.value ?? "") ?? 1,
                forecastInfo: bus.ForeCastInfo1 ?? "",
                isLastBus: (Int(bus.ISLast?.value ?? "") ?? 0) == 1
            )
        }

        return RealtimeStationPayload(
            stationId: realtime.StationID.value,
            serverTime: Self.parseServerDate(realtime.ServerTime),
            firstLastShiftInfo: realtime.FirtLastShiftInfo ?? "",
            cars: cars
        )
    }

    func fetchPlannedDepartures(routeId: String) async throws -> [String: [PlannedDeparture]] {
        let now = Date()
        let sign = BusCrypto.makeSignPart(date: now)
        let encryptedRouteId = BusCrypto.encryptCode(routeId, date: now)

        let serviceURL = String(
            format: Self.displanURLTemplate,
            encryptedRouteId,
            sign.timestamp,
            sign.random,
            sign.signKey
        )

        let data = try await postProxy(serviceURL: serviceURL, now: now)
        let decoded = try JSONDecoder().decode(DisplanResponseDTO.self, from: data)
        guard let result = decoded.result else { return [:] }

        func parseList(_ items: [DisplanItemDTO]?) -> [PlannedDeparture] {
            (items ?? [])
                .compactMap { item -> PlannedDeparture? in
                    guard let rawTime = item.SendTime?.trimmingCharacters(in: .whitespacesAndNewlines),
                          !rawTime.isEmpty else {
                        return nil
                    }
                    let memo = item.Memo?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    return PlannedDeparture(time: rawTime, memo: memo)
                }
                .sorted { lhs, rhs in
                    (lhs.minutesFromMidnight ?? Int.max) < (rhs.minutesFromMidnight ?? Int.max)
                }
        }

        var scheduleBySegmentId: [String: [PlannedDeparture]] = [:]
        if let upId = result.SegupmID?.value {
            scheduleBySegmentId[upId] = parseList(result.SegupmList)
        }
        if let downId = result.SegdownmID?.value {
            scheduleBySegmentId[downId] = parseList(result.SegdownmList)
        }
        return scheduleBySegmentId
    }

    private func postProxy(serviceURL: String, now: Date) async throws -> Data {
        let token = BusCrypto.formatTimestamp(now) + "999999"
        let random = Double.random(in: 0..<1)

        var components = URLComponents(string: Self.proxyBaseURL)
        components?.queryItems = [
            URLQueryItem(name: "token", value: token),
            URLQueryItem(name: "_random", value: String(random)),
            URLQueryItem(name: "is_app_login", value: "0")
        ]

        guard let url = components?.url else {
            throw BusAPIError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 15
        request.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")

        let encodedServiceURL = Self.formURLEncode(serviceURL)
        request.httpBody = Data("url=\(encodedServiceURL)".utf8)

        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw BusAPIError.invalidResponse
        }
        guard (200..<300).contains(httpResponse.statusCode) else {
            throw BusAPIError.httpError(statusCode: httpResponse.statusCode)
        }
        return data
    }

    private static func formURLEncode(_ value: String) -> String {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&+=?")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }

    private static func parseServerDate(_ raw: String?) -> Date? {
        guard let raw, !raw.isEmpty else { return nil }
        for formatter in serverDateFormatters {
            if let date = formatter.date(from: raw) {
                return date
            }
        }
        return nil
    }
}
