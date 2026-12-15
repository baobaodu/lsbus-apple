import SwiftUI

struct ContentView: View {
    @ObservedObject var viewModel: BusViewModel
    @Namespace private var directionIndicatorNS
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showingTimetable = false
    @State private var showingAbout = false
    @State private var showingAddLine = false

    var body: some View {
        VStack(spacing: 0) {
            transitHeader
            mainContent
        }
        .background(TransitTheme.canvas.ignoresSafeArea())
        .sheet(isPresented: $showingTimetable) {
            timetableSheet
        }
        .sheet(isPresented: $showingAbout) {
            aboutSheet
        }
        .sheet(isPresented: $showingAddLine) {
            addLineSheet
        }
    }

    @ViewBuilder
    private var addLineSheet: some View {
        if #available(iOS 16.0, *) {
            AddLineSheetView(viewModel: viewModel)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        } else {
            AddLineSheetView(viewModel: viewModel)
        }
    }

    @ViewBuilder
    private var aboutSheet: some View {
        if #available(iOS 16.0, *) {
            AboutSheetView(viewModel: viewModel)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        } else {
            AboutSheetView(viewModel: viewModel)
        }
    }

    @ViewBuilder
    private var timetableSheet: some View {
        if #available(iOS 16.0, *) {
            TimetableSheetView(viewModel: viewModel)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        } else {
            TimetableSheetView(viewModel: viewModel)
        }
    }

    // MARK: - Header (Headsign + Direction Rail)

    private var transitHeader: some View {
        VStack(spacing: 0) {
            lineHeadsignStrip
            routeMetaStrip

            if !viewModel.segments.isEmpty {
                directionSwitcher
            } else if viewModel.isLoading {
                DirectionSwitcherSkeletonView()
            }

            if let errorMessage = viewModel.errorMessage {
                errorBanner(errorMessage)
            }
        }
        .background(TransitTheme.surface.ignoresSafeArea(edges: .top))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(TransitTheme.hairline)
                .frame(height: 1)
        }
    }

    private var lineHeadsignStrip: some View {
        HStack(spacing: 8) {
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(viewModel.lines) { line in
                            let isSelected = line.code == viewModel.selectedLineCode
                            Button {
                                viewModel.selectLine(line.code)
                            } label: {
                                Text(line.name)
                                    .font(.system(size: 14, weight: isSelected ? .bold : .medium, design: .rounded))
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 7.5)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(isSelected ? TransitTheme.routePine : TransitTheme.surfaceMuted)
                                    )
                                    .foregroundStyle(isSelected ? Color.white : TransitTheme.inkSecondary)
                            }
                            .buttonStyle(.plain)
                            .id(line.code)
                        }

                        Button {
                            showingAddLine = true
                        } label: {
                            HStack(spacing: 3) {
                                Image(systemName: "plus")
                                    .font(.system(size: 11.5, weight: .bold))
                                Text("添加")
                                    .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7.5)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(TransitTheme.routePineSoft)
                            )
                            .foregroundStyle(TransitTheme.routePine)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("添加或管理公交线路")
                    }
                    .padding(.leading, 16)
                    .padding(.trailing, 4)
                }
                .onAppear {
                    proxy.scrollTo(viewModel.selectedLineCode, anchor: .center)
                }
                .onChange(of: viewModel.selectedLineCode) { newCode in
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                        proxy.scrollTo(newCode, anchor: .center)
                    }
                }
            }

            Button {
                Task {
                    if viewModel.segments.isEmpty {
                        await viewModel.loadLineAndCars()
                    } else {
                        await viewModel.refreshCars(force: true)
                    }
                }
            } label: {
                ZStack {
                    Circle()
                        .fill(TransitTheme.surfaceMuted)
                        .frame(width: 32, height: 32)

                    if viewModel.isRefreshingCars {
                        ProgressView()
                            .controlSize(.small)
                            .tint(TransitTheme.routePine)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(TransitTheme.inkPrimary)
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("刷新实时车辆")

            Button {
                showingAbout = true
            } label: {
                ZStack {
                    Circle()
                        .fill(TransitTheme.surfaceMuted)
                        .frame(width: 32, height: 32)
                    Image(systemName: "info")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(TransitTheme.inkPrimary)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("关于与关注设置")
            .padding(.trailing, 14)
        }
        .padding(.top, 10)
        .padding(.bottom, 10)
    }

    private var routeMetaStrip: some View {
        HStack(spacing: 8) {
            if viewModel.isLoading && viewModel.segments.isEmpty {
                SkeletonBlock(width: 126, height: 13, cornerRadius: 4)
                SkeletonBlock(width: 56, height: 18, cornerRadius: 9, tint: TransitTheme.routePineSoft)
                Spacer(minLength: 4)
                SkeletonBlock(width: 68, height: 13, cornerRadius: 4)
            } else {
                HStack(spacing: 4) {
                    Image(systemName: "clock")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(TransitTheme.inkTertiary)
                    Text(viewModel.firstLastTimeStr)
                        .font(.system(size: 12, weight: .medium).monospacedDigit())
                        .foregroundStyle(TransitTheme.inkSecondary)
                        .lineLimit(1)
                }

                if !viewModel.segments.isEmpty {
                    Button {
                        showingTimetable = true
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "calendar.badge.clock")
                                .font(.system(size: 10.5, weight: .semibold))
                            Text("时刻表")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        .foregroundStyle(TransitTheme.routePine)
                        .padding(.horizontal, 7.5)
                        .padding(.vertical, 3)
                        .background(
                            Capsule()
                                .fill(TransitTheme.routePineSoft)
                        )
                    }
                    .buttonStyle(.plain)
                }

                Spacer(minLength: 4)

                if let segment = viewModel.currentSegment {
                    let activeCount = segment.cars.filter { $0.isDeparted }.count
                    if activeCount > 0 {
                        Text("\(activeCount)辆在途")
                            .font(.system(size: 11, weight: .semibold).monospacedDigit())
                            .foregroundStyle(TransitTheme.inkSecondary)
                            .lineLimit(1)
                    }
                }

                HStack(spacing: 4) {
                    Circle()
                        .fill(viewModel.errorMessage == nil ? TransitTheme.routePine : TransitTheme.signalAmber)
                        .frame(width: 6, height: 6)
                    Text(viewModel.refreshTimeStr)
                        .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                        .foregroundStyle(TransitTheme.inkTertiary)
                        .lineLimit(1)
                }
            }
        }
        .frame(minHeight: 22)
        .padding(.horizontal, 16)
        .padding(.bottom, 10)
    }

    private var directionSwitcher: some View {
        HStack(spacing: 0) {
            ForEach(viewModel.segments) { segment in
                let isSelected = segment.id == (viewModel.selectedSegmentId ?? viewModel.segments.first?.id)
                Button {
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.24)) {
                        viewModel.selectedSegmentId = segment.id
                    }
                } label: {
                    let subtitle = segment.directionSubtitle(in: viewModel.segments)
                    VStack(spacing: subtitle == nil ? 8 : 6) {
                        VStack(spacing: 2) {
                            HStack(spacing: 4) {
                                Text("开往")
                                    .font(.system(size: 12, weight: .regular))
                                    .foregroundStyle(isSelected ? TransitTheme.routePine : TransitTheme.inkTertiary)
                                Text(segment.name)
                                    .font(.system(size: 15, weight: isSelected ? .bold : .medium))
                                    .foregroundStyle(isSelected ? TransitTheme.inkPrimary : TransitTheme.inkSecondary)
                                    .lineLimit(1)
                            }
                            if let subtitle {
                                Text(subtitle)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(isSelected ? TransitTheme.routePine.opacity(0.9) : TransitTheme.inkTertiary)
                                    .lineLimit(1)
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.top, 6)

                        ZStack {
                            Rectangle()
                                .fill(Color.clear)
                                .frame(height: 2.5)

                            if isSelected {
                                Capsule()
                                    .fill(TransitTheme.routePine)
                                    .frame(width: 44, height: 2.5)
                                    .matchedGeometryEffect(id: "directionRail", in: directionIndicatorNS)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 13))
                .foregroundStyle(TransitTheme.signalAmber)
            Text(message)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(TransitTheme.inkPrimary)
                .lineLimit(2)
            Spacer(minLength: 8)
            Button("重试") {
                Task {
                    if viewModel.segments.isEmpty {
                        await viewModel.loadLineAndCars()
                    } else {
                        await viewModel.refreshCars(force: true)
                    }
                }
            }
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(TransitTheme.signalAmber)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(TransitTheme.signalAmberSoft)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    // MARK: - Swipeable Route Content

    private var segmentSelection: Binding<String> {
        Binding(
            get: { viewModel.selectedSegmentId ?? viewModel.segments.first?.id ?? "" },
            set: { newValue in
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) {
                    viewModel.selectedSegmentId = newValue
                }
            }
        )
    }

    @ViewBuilder
    private var mainContent: some View {
        ZStack {
            if viewModel.isLoading && viewModel.segments.isEmpty {
                RouteDiagramSkeletonView()
                    .transition(.opacity)
            } else if viewModel.segments.isEmpty {
                emptyStationView
                    .transition(.opacity)
            } else {
                TabView(selection: segmentSelection) {
                    ForEach(viewModel.segments) { segment in
                        segmentRouteDiagram(for: segment)
                            .tag(segment.id)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .id(viewModel.selectedLineCode)
                .ignoresSafeArea(edges: .bottom)
                .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: viewModel.segments.isEmpty)
    }

    private var emptyStationView: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: "bus")
                .font(.system(size: 36, weight: .light))
                .foregroundStyle(TransitTheme.inkTertiary)
            Text("暂未获取到该线路站点")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(TransitTheme.inkSecondary)
            Button {
                Task { await viewModel.loadLineAndCars() }
            } label: {
                Text("重新加载")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(TransitTheme.routePine)
                    )
            }
            .buttonStyle(.plain)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private func segmentRouteDiagram(for segment: BusSegment) -> some View {
        if segment.stations.isEmpty {
            emptyStationView
        } else {
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(segment.stations.enumerated()), id: \.element.id) { index, station in
                        let isFirst = index == 0
                        let isLast = index == segment.stations.count - 1
                        let allCarsAtStation = segment.cars(for: station.id)
                        let departedCars = allCarsAtStation.filter { $0.isDeparted }
                        // Active departed buses stopped at this station (or at the final terminal) sit on the station row;
                        // active buses already departed (`leaveOrStop == 1`) sit on the track segment below;
                        // un-departed pending buses (`departureState != 1`) show a muted pending tag at origin.
                        let stoppedCars = departedCars.filter { $0.leaveOrStop == 0 || isLast }
                        let enRouteCars = isLast ? [] : departedCars.filter { $0.leaveOrStop == 1 }
                        let pendingCars = isLast ? [] : allCarsAtStation.filter { !$0.isDeparted }
                        let isImportant = viewModel.isImportantStation(station.name)
                        let estimate: NextBusEstimate? = isImportant
                            ? segment.nextBusEstimate(forStationAt: index, now: viewModel.refreshTime ?? Date())
                            : nil

                        TransitStationRow(
                            station: station,
                            stoppedCars: stoppedCars,
                            pendingCars: pendingCars,
                            isImportant: isImportant,
                            nextBusEstimate: estimate,
                            isLoadingETA: !viewModel.hasLoadedCarsForCurrentLine,
                            isFirst: isFirst,
                            isLast: isLast
                        ) {
                            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                                viewModel.toggleWatchedStation(station.name)
                            }
                        }

                        if !enRouteCars.isEmpty {
                            TransitEnRouteBusRow(cars: enRouteCars)
                        }
                    }
                }
                .padding(.vertical, 12)
                .background(TransitTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(TransitTheme.hairline, lineWidth: 1)
                )
                .padding(.horizontal, 12)
                .padding(.top, 10)
                .padding(.bottom, 12)

                Text("轻点任意站点可关注 / 取消关注并显示预计到站")
                    .font(.system(size: 11.5))
                    .foregroundStyle(TransitTheme.inkTertiary)
                    .padding(.bottom, 32)
            }
            .refreshable {
                await viewModel.refreshCars(force: true)
            }
        }
    }
}

// MARK: - Transit Station Row

private struct TransitStationRow: View {
    let station: BusStation
    let stoppedCars: [BusCar]
    let pendingCars: [BusCar]
    let isImportant: Bool
    let nextBusEstimate: NextBusEstimate?
    let isLoadingETA: Bool
    let isFirst: Bool
    let isLast: Bool
    let onToggleWatch: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            spineNode

            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(station.name)
                            .font(.system(
                                size: isImportant ? 16.5 : 15.5,
                                weight: (isImportant || isFirst || isLast) ? .bold : .medium
                            ))
                            .foregroundStyle(isImportant ? TransitTheme.inkPrimary : TransitTheme.inkPrimary)

                        if isFirst {
                            terminalBadge("始")
                        } else if isLast {
                            terminalBadge("终")
                        }

                        if isImportant {
                            Text("关注")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(TransitTheme.watchedCrimson)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(
                                    Capsule()
                                        .fill(TransitTheme.watchedCrimson.opacity(0.14))
                                )
                        }
                    }

                    if !stoppedCars.isEmpty || !pendingCars.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(stoppedCars) { car in
                                LiveBusTag(car: car, mode: .stopped)
                            }
                            ForEach(pendingCars) { car in
                                LiveBusTag(car: car, mode: .pending)
                            }
                        }
                    }
                }

                Spacer(minLength: 8)

                if isImportant && isLoadingETA {
                    VStack(alignment: .trailing, spacing: 5) {
                        SkeletonBlock(width: 44, height: 18, cornerRadius: 5, tint: TransitTheme.watchedCrimson.opacity(0.14))
                        SkeletonBlock(width: 56, height: 11, cornerRadius: 4, tint: TransitTheme.watchedCrimson.opacity(0.10))
                    }
                } else if let nextBusEstimate {
                    WatchedStationETAColumn(estimate: nextBusEstimate)
                }
            }
            .padding(.vertical, isImportant ? 12 : 10)
            .padding(.horizontal, 12)
            .background(
                Group {
                    if isImportant {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(TransitTheme.watchedCrimsonSoft)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(TransitTheme.watchedCrimson.opacity(0.18), lineWidth: 1)
                            )
                    }
                }
            )
            .padding(.vertical, isImportant ? 3 : 0)
        }
        .padding(.leading, 12)
        .padding(.trailing, 14)
        .contentShape(Rectangle())
        .onTapGesture(perform: onToggleWatch)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(isImportant ? "轻点取消关注该站点" : "轻点关注该站点并显示预计到站")
    }

    private func terminalBadge(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(TransitTheme.routePine)
            .padding(.horizontal, 5)
            .padding(.vertical, 1.5)
            .background(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(TransitTheme.routePineSoft)
            )
    }

    private var spineNode: some View {
        ZStack {
            VStack(spacing: 0) {
                Rectangle()
                    .fill(isFirst ? Color.clear : TransitTheme.routePine)
                    .frame(width: TransitTheme.spineWidth)

                Rectangle()
                    .fill(isLast ? Color.clear : TransitTheme.routePine)
                    .frame(width: TransitTheme.spineWidth)
            }

            if !stoppedCars.isEmpty {
                // Live bus stopped directly at this station
                ZStack {
                    Circle()
                        .fill(TransitTheme.routePine.opacity(0.22))
                        .frame(width: 24, height: 24)
                    Circle()
                        .fill(TransitTheme.routePine)
                        .frame(width: 16, height: 16)
                    Image(systemName: "bus.fill")
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundStyle(.white)
                }
            } else if isImportant {
                // Watched station crimson double-ring
                ZStack {
                    Circle()
                        .fill(TransitTheme.watchedCrimson.opacity(0.18))
                        .frame(width: 22, height: 22)
                    Circle()
                        .fill(TransitTheme.surface)
                        .frame(width: 13, height: 13)
                    Circle()
                        .stroke(TransitTheme.watchedCrimson, lineWidth: 3)
                        .frame(width: 13, height: 13)
                }
            } else if isFirst || isLast {
                // Origin / terminal solid node
                ZStack {
                    Circle()
                        .fill(TransitTheme.routePine)
                        .frame(width: 14, height: 14)
                    Circle()
                        .fill(TransitTheme.surface)
                        .frame(width: 5, height: 5)
                }
            } else {
                // Standard transit stop ring
                Circle()
                    .fill(TransitTheme.surface)
                    .frame(width: 10, height: 10)
                    .overlay(
                        Circle()
                            .stroke(TransitTheme.routePine, lineWidth: 2.5)
                    )
            }
        }
        .frame(width: TransitTheme.gutterWidth)
    }
}

// MARK: - En-Route Bus Track Slot (Between Stations)

private struct TransitEnRouteBusRow: View {
    let cars: [BusCar]

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            ZStack {
                Rectangle()
                    .fill(TransitTheme.routePine)
                    .frame(width: TransitTheme.spineWidth)

                ZStack {
                    Circle()
                        .fill(TransitTheme.routePine.opacity(0.20))
                        .frame(width: 24, height: 24)
                    Circle()
                        .fill(TransitTheme.routePine)
                        .frame(width: 16, height: 16)
                    Image(systemName: "bus.fill")
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
            .frame(width: TransitTheme.gutterWidth)

            VStack(alignment: .leading, spacing: 4) {
                ForEach(cars) { car in
                    LiveBusTag(car: car, mode: .enRoute)
                }
            }
            .padding(.vertical, 5)
            .padding(.leading, 12)

            Spacer(minLength: 0)
        }
        .padding(.leading, 12)
        .padding(.trailing, 14)
    }
}

// MARK: - Live Bus Tag

private struct LiveBusTag: View {
    enum Mode {
        case stopped
        case enRoute
        case pending
    }

    let car: BusCar
    let mode: Mode

    private var stateLabel: String {
        switch mode {
        case .stopped: return "已进站"
        case .enRoute: return "行驶中"
        case .pending: return "待发车"
        }
    }

    private var timeLabel: String {
        mode == .pending ? car.pendingDepartureTime : car.displayTime
    }

    var body: some View {
        HStack(spacing: 6) {
            Text(car.name)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(mode == .pending ? TransitTheme.inkSecondary : TransitTheme.routePine)

            Text(stateLabel)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(mode == .pending ? TransitTheme.inkTertiary : TransitTheme.routePine.opacity(0.85))

            if !timeLabel.isEmpty {
                Text(timeLabel)
                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                    .foregroundStyle(mode == .pending ? TransitTheme.inkSecondary : TransitTheme.inkTertiary)
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(mode == .pending ? TransitTheme.surfaceMuted : TransitTheme.routePineSoft)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(mode == .pending ? TransitTheme.hairline : Color.clear, lineWidth: 1)
        )
    }
}

// MARK: - Watched Station Right-Aligned ETA Readout

private struct WatchedStationETAColumn: View {
    let estimate: NextBusEstimate

    var body: some View {
        VStack(alignment: .trailing, spacing: 2) {
            switch estimate {
            case .arrived:
                Text("已到站")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(TransitTheme.routePine)
                Text("可立即上车")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(TransitTheme.inkSecondary)

            case .approaching(let stopsAway, let estimatedMinutes, let isArrivingSoon, _):
                if isArrivingSoon {
                    Text("即将到站")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(TransitTheme.routePine)
                    Text("约 1 分钟")
                        .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                        .foregroundStyle(TransitTheme.routePine.opacity(0.85))
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text("\(stopsAway)")
                            .font(.system(size: 20, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(TransitTheme.signalAmber)
                        Text("站")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(TransitTheme.signalAmber)
                    }
                    Text(NextBusEstimate.formatDuration(estimatedMinutes, compact: false))
                        .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                        .foregroundStyle(TransitTheme.inkSecondary)
                }

            case .scheduled(let departureTime, let stopsFromStart, let estimatedMinutes):
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(departureTime)
                        .font(.system(size: 15, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(TransitTheme.inkPrimary)
                    Text("发车")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(TransitTheme.inkSecondary)
                }
                Text(stopsFromStart == 0
                     ? NextBusEstimate.formatDuration(estimatedMinutes, compact: false)
                     : "距始发\(stopsFromStart)站 \(NextBusEstimate.formatDuration(estimatedMinutes, compact: true))")
                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                    .foregroundStyle(TransitTheme.inkTertiary)

            case .noBus:
                Text("暂无车")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(TransitTheme.inkTertiary)
            }
        }
        .multilineTextAlignment(.trailing)
    }
}

#Preview {
    ContentView(viewModel: BusViewModel())
}
