import SwiftUI

struct TimetableSheetView: View {
    @ObservedObject var viewModel: BusViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var tabNS

    @State private var activeSegmentId: String

    private let gridColumns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)

    init(viewModel: BusViewModel) {
        self.viewModel = viewModel
        let initialId = viewModel.selectedSegmentId ?? viewModel.segments.first?.id ?? ""
        _activeSegmentId = State(initialValue: initialId)
    }

    private var activeSegment: BusSegment? {
        viewModel.segments.first { $0.id == activeSegmentId } ?? viewModel.segments.first
    }

    var body: some View {
        VStack(spacing: 0) {
            sheetHeader

            if viewModel.segments.count > 1 {
                directionTabs
            }

            Divider()
                .overlay(TransitTheme.hairline)

            if let segment = activeSegment {
                timetableBody(for: segment)
            } else {
                emptyStateView
            }
        }
        .background(TransitTheme.canvas.ignoresSafeArea())
        .task {
            if let seg = activeSegment, seg.plannedDepartures.isEmpty {
                await viewModel.refreshPlannedDepartures()
            }
        }
    }

    // MARK: - Header

    private var sheetHeader: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(viewModel.currentLine.name) 发车时刻表")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(TransitTheme.inkPrimary)

                Text(todayDateLabel)
                    .font(.system(size: 12, weight: .medium).monospacedDigit())
                    .foregroundStyle(TransitTheme.inkTertiary)
            }

            Spacer()

            Button {
                dismiss()
            } label: {
                ZStack {
                    Circle()
                        .fill(TransitTheme.surfaceMuted)
                        .frame(width: 30, height: 30)
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(TransitTheme.inkSecondary)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("关闭时刻表")
        }
        .padding(.horizontal, 18)
        .padding(.top, 18)
        .padding(.bottom, 12)
        .background(TransitTheme.surface)
    }

    private var directionTabs: some View {
        HStack(spacing: 0) {
            ForEach(viewModel.segments) { segment in
                let isSelected = segment.id == activeSegment?.id
                Button {
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) {
                        activeSegmentId = segment.id
                    }
                } label: {
                    let subtitle = segment.directionSubtitle(in: viewModel.segments)
                    VStack(spacing: subtitle == nil ? 7 : 5) {
                        VStack(spacing: 2) {
                            HStack(spacing: 4) {
                                Text("开往")
                                    .font(.system(size: 12, weight: .regular))
                                    .foregroundStyle(isSelected ? TransitTheme.routePine : TransitTheme.inkTertiary)
                                Text(segment.name)
                                    .font(.system(size: 14, weight: isSelected ? .bold : .medium))
                                    .foregroundStyle(isSelected ? TransitTheme.inkPrimary : TransitTheme.inkSecondary)
                                    .lineLimit(1)
                            }
                            if let subtitle {
                                Text(subtitle)
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundStyle(isSelected ? TransitTheme.routePine.opacity(0.9) : TransitTheme.inkTertiary)
                                    .lineLimit(1)
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.top, 4)

                        ZStack {
                            Rectangle()
                                .fill(Color.clear)
                                .frame(height: 2.5)
                            if isSelected {
                                Capsule()
                                    .fill(TransitTheme.routePine)
                                    .frame(width: 40, height: 2.5)
                                    .matchedGeometryEffect(id: "sheetDirRail", in: tabNS)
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
        .background(TransitTheme.surface)
    }

    // MARK: - Body

    @ViewBuilder
    private func timetableBody(for segment: BusSegment) -> some View {
        if viewModel.isLoadingTimetable && segment.plannedDepartures.isEmpty {
            TimetableSkeletonView()
        } else if segment.plannedDepartures.isEmpty {
            emptyStateView
        } else {
            let now = viewModel.refreshTime ?? Date()
            let nextIndex = segment.nextPlannedDepartureIndex(after: now)
            let remainingCount = nextIndex.map { segment.plannedDepartures.count - $0 } ?? 0

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    nextDepartureSummaryCard(
                        segment: segment,
                        nextIndex: nextIndex,
                        remainingCount: remainingCount,
                        now: now
                    )

                    LazyVGrid(columns: gridColumns, spacing: 8) {
                        ForEach(Array(segment.plannedDepartures.enumerated()), id: \.element.id) { index, item in
                            let state: CellState = {
                                if let nextIndex {
                                    if index == nextIndex { return .next }
                                    if index < nextIndex { return .past }
                                    return .upcoming
                                }
                                return .past
                            }()

                            departureCell(item: item, state: state)
                        }
                    }

                    Text("发车计划来自公交调度系统，实际发车可能随路况微调。")
                        .font(.system(size: 11.5))
                        .foregroundStyle(TransitTheme.inkTertiary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 4)
                        .padding(.bottom, 12)
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
            }
        }
    }

    private func nextDepartureSummaryCard(
        segment: BusSegment,
        nextIndex: Int?,
        remainingCount: Int,
        now: Date
    ) -> some View {
        HStack(alignment: .center, spacing: 12) {
            if let nextIndex, let nextDep = segment.nextPlannedDeparture(after: now) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("下一班计划发车")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(TransitTheme.inkSecondary)

                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(nextDep.timeString)
                            .font(.system(size: 28, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(TransitTheme.routePine)

                        Text(formatWaitDuration(nextDep.waitMinutes))
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(TransitTheme.routePine)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(
                                Capsule()
                                    .fill(TransitTheme.routePineSoft)
                            )
                    }

                    let memo = segment.plannedDepartures[nextIndex].memo
                    if !memo.isEmpty {
                        Text("备注：\(memo)")
                            .font(.system(size: 11.5))
                            .foregroundStyle(TransitTheme.inkSecondary)
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 3) {
                    Text("今日班次状态")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(TransitTheme.inkSecondary)
                    Text("今日计划班次已全部发车")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(TransitTheme.inkPrimary)
                }
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 4) {
                Text("共 \(segment.plannedDepartures.count) 班")
                    .font(.system(size: 13, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(TransitTheme.inkPrimary)
                if remainingCount > 0 {
                    Text("剩余 \(remainingCount) 班")
                        .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                        .foregroundStyle(TransitTheme.inkSecondary)
                } else if let first = segment.plannedDepartures.first?.formattedTime,
                          let last = segment.plannedDepartures.last?.formattedTime {
                    Text("\(first) – \(last)")
                        .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                        .foregroundStyle(TransitTheme.inkTertiary)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(TransitTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(TransitTheme.hairline, lineWidth: 1)
        )
    }

    private enum CellState {
        case past
        case next
        case upcoming
    }

    private func departureCell(item: PlannedDeparture, state: CellState) -> some View {
        VStack(spacing: 2) {
            Text(item.formattedTime)
                .font(.system(
                    size: 15,
                    weight: state == .next ? .bold : (state == .upcoming ? .semibold : .medium),
                    design: .rounded
                ).monospacedDigit())
                .foregroundStyle(
                    state == .next
                        ? Color.white
                        : (state == .upcoming ? TransitTheme.inkPrimary : TransitTheme.inkTertiary)
                )

            if state == .next {
                Text(item.memo.isEmpty ? "下一班" : item.memo)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.9))
                    .lineLimit(1)
            } else if !item.memo.isEmpty {
                Text(item.memo)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(state == .upcoming ? TransitTheme.inkSecondary : TransitTheme.inkTertiary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 46)
        .padding(.horizontal, 4)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(
                    state == .next
                        ? TransitTheme.routePine
                        : (state == .upcoming ? TransitTheme.surface : TransitTheme.surfaceMuted.opacity(0.65))
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(state == .upcoming ? TransitTheme.hairline : Color.clear, lineWidth: 1)
        )
    }

    private var emptyStateView: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: "calendar.badge.clock")
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(TransitTheme.inkTertiary)
            Text("暂无当日计划发车时刻表")
                .font(.system(size: 14.5, weight: .medium))
                .foregroundStyle(TransitTheme.inkSecondary)
            Button {
                Task { await viewModel.refreshPlannedDepartures() }
            } label: {
                Text("重新获取")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 9)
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

    // MARK: - Formatters

    private var todayDateLabel: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy年M月d日 EEEE"
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        return formatter.string(from: viewModel.refreshTime ?? Date())
    }

    private func formatWaitDuration(_ minutes: Int) -> String {
        if minutes < 60 {
            return "\(minutes)分钟后"
        }
        let h = minutes / 60
        let m = minutes % 60
        return m == 0 ? "\(h)小时后" : "\(h)小时\(m)分后"
    }
}
