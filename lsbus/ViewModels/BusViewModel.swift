import Combine
import Foundation
import SwiftUI

@MainActor
final class BusViewModel: ObservableObject {
    @Published private(set) var lines: [BusLine] = BusLine.presets
    @Published var selectedLineCode: String = "line230"
    @Published private(set) var segments: [BusSegment] = []
    @Published var selectedSegmentId: String? {
        didSet {
            guard let id = selectedSegmentId,
                  !id.isEmpty,
                  segments.contains(where: { $0.id == id }) else {
                return
            }
            saveSegmentId(id, for: selectedLineCode)
        }
    }
    @Published private(set) var isLoading: Bool = true
    @Published private(set) var isRefreshingCars: Bool = false
    @Published private(set) var isLoadingTimetable: Bool = false
    @Published private(set) var hasLoadedCarsForCurrentLine: Bool = false
    @Published private(set) var errorMessage: String?
    @Published private(set) var refreshTime: Date?
    @Published private(set) var watchedStationNames: Set<String> = BusLine.importantStationNames
    @Published private(set) var allRoutes: [BusRouteCatalogItem] = []
    @Published private(set) var isLoadingAllRoutes: Bool = false
    @Published private(set) var allRoutesError: String?

    private var refreshLocalTime: Date?
    private var autoRefreshTask: Task<Void, Never>?
    private let apiService: BusAPIServiceProtocol
    private let userDefaults: UserDefaults

    private static let lastLineKey = "lsbus.lastSelectedLineCode"
    private static let lastSegmentsByLineKey = "lsbus.lastSelectedSegmentsByLine"
    private static let watchedStationsKey = "lsbus.watchedStationNames"
    private static let savedLinesKey = "lsbus.savedLines"

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter
    }()

    init(apiService: BusAPIServiceProtocol? = nil, userDefaults: UserDefaults = .standard) {
        self.apiService = apiService ?? BusAPIService()
        self.userDefaults = userDefaults

        if let data = userDefaults.data(forKey: Self.savedLinesKey),
           let decoded = try? JSONDecoder().decode([BusLine].self, from: data),
           !decoded.isEmpty {
            self.lines = decoded
        }

        if let savedCode = userDefaults.string(forKey: Self.lastLineKey),
           self.lines.contains(where: { $0.code == savedCode }) {
            self.selectedLineCode = savedCode
        } else if let firstCode = self.lines.first?.code {
            self.selectedLineCode = firstCode
        }

        if let savedWatched = userDefaults.stringArray(forKey: Self.watchedStationsKey) {
            self.watchedStationNames = Set(savedWatched)
        }
    }

    deinit {
        autoRefreshTask?.cancel()
    }

    var currentLine: BusLine {
        lines.first { $0.code == selectedLineCode } ?? lines[0]
    }

    var currentSegment: BusSegment? {
        segments.first { $0.id == selectedSegmentId }
    }

    var stations: [BusStation] {
        currentSegment?.stations ?? []
    }

    var firstLastTimeStr: String {
        let info = currentSegment?.firstLastTimeStr ?? ""
        if info.isEmpty {
            return "首末班 加载中..."
        }
        return info
            .replacingOccurrences(of: "--", with: " – ")
            .replacingOccurrences(of: "：", with: " ")
    }

    var refreshTimeStr: String {
        guard let refreshTime else { return "--:--:--" }
        return Self.timeFormatter.string(from: refreshTime)
    }

    func selectLine(_ code: String) {
        guard code != selectedLineCode else { return }
        selectedLineCode = code
        userDefaults.set(code, forKey: Self.lastLineKey)
        Task {
            await loadLineAndCars()
        }
    }

    func loadLineAndCars() async {
        let targetLine = currentLine
        isLoading = true
        hasLoadedCarsForCurrentLine = false
        errorMessage = nil
        segments = []
        selectedSegmentId = nil

        do {
            let fetchedSegments = try await apiService.fetchRouteSegments(routeId: targetLine.routeId)
            // Ignore stale response if user switched lines while loading
            guard selectedLineCode == targetLine.code else { return }

            segments = fetchedSegments
            if let savedId = savedSegmentId(for: targetLine.code),
               fetchedSegments.contains(where: { $0.id == savedId }) {
                selectedSegmentId = savedId
            } else {
                selectedSegmentId = fetchedSegments.first?.id
            }

            async let plannedTask: [String: [PlannedDeparture]]? = try? apiService.fetchPlannedDepartures(routeId: targetLine.routeId)
            await refreshCars(force: true)
            if let plannedBySegment = await plannedTask, selectedLineCode == targetLine.code {
                applyPlannedDepartures(plannedBySegment)
            }
            if selectedLineCode == targetLine.code {
                hasLoadedCarsForCurrentLine = true
            }
            isLoading = false
        } catch {
            guard selectedLineCode == targetLine.code else { return }
            if Self.isCancellationError(error) {
                return
            }
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }

    func refreshCars(force: Bool = false) async {
        guard !segments.isEmpty else { return }
        if !force, let last = refreshLocalTime, Date().timeIntervalSince(last) <= 3.0 {
            return
        }

        let targetLine = currentLine
        let stationIds = resolveQueryStationIds(for: targetLine, segments: segments)
        guard !stationIds.isEmpty else { return }
        isRefreshingCars = true
        defer { isRefreshingCars = false }

        do {
            try await withThrowingTaskGroup(of: RealtimeStationPayload.self) { group in
                for stationId in stationIds {
                    group.addTask { [apiService] in
                        try await apiService.fetchRealtimeCars(
                            routeId: targetLine.routeId,
                            stationId: stationId
                        )
                    }
                }

                for try await payload in group {
                    guard selectedLineCode == targetLine.code else { return }
                    applyRealtimePayload(payload)
                }
            }
            errorMessage = nil
        } catch {
            guard selectedLineCode == targetLine.code else { return }
            if Self.isCancellationError(error) {
                return
            }
            // Keep existing station list visible; surface error banner
            errorMessage = error.localizedDescription
        }
    }

    func cars(for stationId: String) -> [BusCar] {
        currentSegment?.cars(for: stationId) ?? []
    }

    func isImportantStation(_ stationName: String) -> Bool {
        watchedStationNames.contains(stationName)
    }

    func toggleWatchedStation(_ stationName: String) {
        if watchedStationNames.contains(stationName) {
            watchedStationNames.remove(stationName)
        } else {
            watchedStationNames.insert(stationName)
        }
        userDefaults.set(Array(watchedStationNames).sorted(), forKey: Self.watchedStationsKey)
    }

    func resetWatchedStations() {
        watchedStationNames = BusLine.importantStationNames
        userDefaults.set(Array(watchedStationNames).sorted(), forKey: Self.watchedStationsKey)
    }

    // MARK: - Line Catalog & Management

    func loadAllRoutes(force: Bool = false) async {
        if !force, !allRoutes.isEmpty { return }
        isLoadingAllRoutes = true
        allRoutesError = nil
        defer { isLoadingAllRoutes = false }

        do {
            allRoutes = try await apiService.fetchAllRoutes()
        } catch {
            if Self.isCancellationError(error) { return }
            allRoutesError = error.localizedDescription
        }
    }

    func isLineAdded(routeId: String) -> Bool {
        lines.contains { $0.routeId == routeId }
    }

    func addLine(_ item: BusRouteCatalogItem, selectImmediately: Bool = true) {
        if let existing = lines.first(where: { $0.routeId == item.routeId }) {
            if selectImmediately {
                selectLine(existing.code)
            }
            return
        }

        let newLine = BusLine(
            code: "route_\(item.routeId)",
            name: item.name,
            routeId: item.routeId
        )
        lines.append(newLine)
        saveLines()

        if selectImmediately {
            selectLine(newLine.code)
        }
    }

    func removeLine(routeId: String) {
        guard lines.count > 1,
              let index = lines.firstIndex(where: { $0.routeId == routeId }) else {
            return
        }
        let removed = lines.remove(at: index)
        saveLines()

        if selectedLineCode == removed.code, let fallback = lines.first {
            selectLine(fallback.code)
        }
    }

    func moveLines(fromOffsets source: IndexSet, toOffset destination: Int) {
        lines.move(fromOffsets: source, toOffset: destination)
        saveLines()
    }

    func moveLine(from sourceIndex: Int, to destinationIndex: Int) {
        guard sourceIndex != destinationIndex,
              lines.indices.contains(sourceIndex),
              lines.indices.contains(destinationIndex) else {
            return
        }
        let toOffset = destinationIndex > sourceIndex ? destinationIndex + 1 : destinationIndex
        lines.move(fromOffsets: IndexSet(integer: sourceIndex), toOffset: toOffset)
        saveLines()
    }

    func resetLinesToPresets() {
        lines = BusLine.presets
        saveLines()
        if !lines.contains(where: { $0.code == selectedLineCode }), let first = lines.first {
            selectLine(first.code)
        }
    }

    private func saveLines() {
        if let data = try? JSONEncoder().encode(lines) {
            userDefaults.set(data, forKey: Self.savedLinesKey)
        }
    }

    /// Resolves one query station ID per direction segment so realtime bus queries work
    /// for both preset lines and dynamically added routes.
    private func resolveQueryStationIds(for line: BusLine, segments: [BusSegment]) -> [String] {
        var resolved: [String] = []
        for (idx, seg) in segments.enumerated() {
            let otherIds = Set(
                segments.enumerated()
                    .filter { $0.offset != idx }
                    .flatMap { $0.element.stations.map(\.id) }
            )
            if let uniqueLast = seg.stations.last(where: { !otherIds.contains($0.id) }) {
                resolved.append(uniqueLast.id)
            } else if let last = seg.stations.last {
                resolved.append(last.id)
            }
        }
        if !resolved.isEmpty {
            return resolved
        }
        return [line.stationId1, line.stationId2].compactMap { $0 }
    }

    func startAutoRefresh() {
        autoRefreshTask?.cancel()
        autoRefreshTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                guard !Task.isCancelled, let self else { break }
                if self.segments.isEmpty {
                    await self.loadLineAndCars()
                } else {
                    await self.refreshCars(force: false)
                }
            }
        }
    }

    func stopAutoRefresh() {
        autoRefreshTask?.cancel()
        autoRefreshTask = nil
    }

    func refreshPlannedDepartures() async {
        let targetLine = currentLine
        isLoadingTimetable = true
        defer { isLoadingTimetable = false }

        if let plannedBySegment = try? await apiService.fetchPlannedDepartures(routeId: targetLine.routeId),
           selectedLineCode == targetLine.code {
            applyPlannedDepartures(plannedBySegment)
        }
    }

    private static func isCancellationError(_ error: Error) -> Bool {
        if error is CancellationError || Task.isCancelled {
            return true
        }
        if let urlError = error as? URLError, urlError.code == .cancelled {
            return true
        }
        let nsError = error as NSError
        return nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled
    }

    private func savedSegmentId(for lineCode: String) -> String? {
        let map = userDefaults.dictionary(forKey: Self.lastSegmentsByLineKey) as? [String: String]
        return map?[lineCode]
    }

    private func saveSegmentId(_ segmentId: String, for lineCode: String) {
        var map = (userDefaults.dictionary(forKey: Self.lastSegmentsByLineKey) as? [String: String]) ?? [:]
        guard map[lineCode] != segmentId else { return }
        map[lineCode] = segmentId
        userDefaults.set(map, forKey: Self.lastSegmentsByLineKey)
    }

    private func applyPlannedDepartures(_ plannedBySegment: [String: [PlannedDeparture]]) {
        for idx in segments.indices {
            if let times = plannedBySegment[segments[idx].id] {
                segments[idx].plannedDepartures = times
            }
        }
    }

    private func applyRealtimePayload(_ payload: RealtimeStationPayload) {
        if let index = segments.firstIndex(where: { seg in
            seg.stations.contains { $0.id == payload.stationId }
        }) {
            segments[index].cars = payload.cars
            segments[index].firstLastTimeStr = payload.firstLastShiftInfo
        }
        if let serverTime = payload.serverTime {
            refreshTime = serverTime
        }
        refreshLocalTime = Date()
        isLoading = false
    }
}
