import SwiftUI

struct ContentView: View {
    @ObservedObject var viewModel: BusViewModel

    var body: some View {
        CompatNavigationStack {
            VStack(spacing: 0) {
                lineSelectorBar
                Divider()
                statusHeader
                mainContent
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("实时公交")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        Task {
                            if viewModel.segments.isEmpty {
                                await viewModel.loadLineAndCars()
                            } else {
                                await viewModel.refreshCars(force: true)
                            }
                        }
                    } label: {
                        if viewModel.isRefreshingCars {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Image(systemName: "arrow.clockwise")
                        }
                    }
                    .accessibilityLabel("刷新")
                }
            }
        }
    }

    // MARK: - Subviews

    private var lineSelectorBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(viewModel.lines) { line in
                    let isSelected = line.code == viewModel.selectedLineCode
                    Button {
                        viewModel.selectLine(line.code)
                    } label: {
                        Text(line.name)
                            .font(.subheadline.weight(isSelected ? .semibold : .medium))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(
                                Capsule()
                                    .fill(isSelected ? Color.accentColor : Color(.secondarySystemGroupedBackground))
                            )
                            .foregroundStyle(isSelected ? .white : .primary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .background(Color(.systemBackground))
    }

    private var segmentSelection: Binding<String> {
        Binding(
            get: { viewModel.selectedSegmentId ?? viewModel.segments.first?.id ?? "" },
            set: { viewModel.selectedSegmentId = $0 }
        )
    }

    private var animatedSegmentSelection: Binding<String> {
        Binding(
            get: { viewModel.selectedSegmentId ?? viewModel.segments.first?.id ?? "" },
            set: { newValue in
                withAnimation(.easeInOut(duration: 0.25)) {
                    viewModel.selectedSegmentId = newValue
                }
            }
        )
    }

    private var statusHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !viewModel.segments.isEmpty {
                Picker("方向", selection: animatedSegmentSelection) {
                    ForEach(viewModel.segments) { segment in
                        Text(segment.name).tag(segment.id)
                    }
                }
                .pickerStyle(.segmented)
            }

            HStack(spacing: 12) {
                Label(viewModel.firstLastTimeStr, systemImage: "clock")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Spacer()

                HStack(spacing: 4) {
                    Circle()
                        .fill(viewModel.errorMessage == nil ? Color.green : Color.orange)
                        .frame(width: 6, height: 6)
                    Text("刷新 \(viewModel.refreshTimeStr)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }

            if let errorMessage = viewModel.errorMessage {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                    Spacer()
                    Button("重试") {
                        Task {
                            if viewModel.segments.isEmpty {
                                await viewModel.loadLineAndCars()
                            } else {
                                await viewModel.refreshCars(force: true)
                            }
                        }
                    }
                    .font(.caption.weight(.semibold))
                }
                .padding(8)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.orange.opacity(0.12))
                )
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color(.systemBackground))
    }

    @ViewBuilder
    private var mainContent: some View {
        if viewModel.isLoading && viewModel.segments.isEmpty {
            VStack(spacing: 12) {
                Spacer()
                ProgressView("加载线路与实时车辆...")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .frame(maxWidth: .infinity)
        } else if viewModel.segments.isEmpty {
            emptyStationView
        } else {
            TabView(selection: segmentSelection) {
                ForEach(viewModel.segments) { segment in
                    segmentStationList(for: segment)
                        .tag(segment.id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .id(viewModel.selectedLineCode)
        }
    }

    private var emptyStationView: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "bus.doubledecker")
                .font(.system(size: 40))
                .foregroundStyle(.tertiary)
            Text("暂无站点数据")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Button("重新加载") {
                Task { await viewModel.loadLineAndCars() }
            }
            .buttonStyle(.borderedProminent)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func segmentStationList(for segment: BusSegment) -> some View {
        if segment.stations.isEmpty {
            emptyStationView
        } else {
            List {
                ForEach(Array(segment.stations.enumerated()), id: \.element.id) { index, station in
                    let cars = segment.cars(for: station.id)
                    let isImportant = viewModel.isImportantStation(station.name)
                    StationRowView(
                        station: station,
                        cars: cars,
                        isImportant: isImportant,
                        isFirst: index == 0,
                        isLast: index == segment.stations.count - 1
                    )
                    .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
                    .listRowSeparator(.hidden)
                }
            }
            .listStyle(.plain)
            .refreshable {
                await viewModel.refreshCars(force: true)
            }
        }
    }
}

// MARK: - Station Row

private struct StationRowView: View {
    let station: BusStation
    let cars: [BusCar]
    let isImportant: Bool
    let isFirst: Bool
    let isLast: Bool

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            timelineIndicator

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(station.name)
                        .font(.body.weight(isImportant ? .semibold : .regular))
                        .foregroundStyle(isImportant ? .red : .primary)

                    if isImportant {
                        Text("关注")
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(Color.red.opacity(0.12)))
                            .foregroundStyle(.red)
                    }
                }

                if !cars.isEmpty {
                    BusBadgeList(cars: cars)
                }
            }
            .padding(.vertical, 10)

            Spacer(minLength: 0)
        }
    }

    private var timelineIndicator: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(isFirst ? Color.clear : Color(.separator))
                .frame(width: 2)

            ZStack {
                Circle()
                    .fill(dotColor)
                    .frame(width: cars.isEmpty ? 10 : 14, height: cars.isEmpty ? 10 : 14)

                if !cars.isEmpty {
                    Circle()
                        .stroke(dotColor.opacity(0.35), lineWidth: 4)
                        .frame(width: 20, height: 20)
                }
            }

            Rectangle()
                .fill(isLast ? Color.clear : Color(.separator))
                .frame(width: 2)
        }
        .frame(width: 22)
    }

    private var dotColor: Color {
        if !cars.isEmpty {
            return .accentColor
        }
        return isImportant ? .red : Color(.systemGray3)
    }
}

// MARK: - iOS 15 Compatibility Helpers

private struct CompatNavigationStack<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        if #available(iOS 16.0, *) {
            NavigationStack(root: content)
        } else {
            NavigationView(content: content)
                .navigationViewStyle(.stack)
        }
    }
}

private struct BusBadgeList: View {
    let cars: [BusCar]

    var body: some View {
        if #available(iOS 16.0, *) {
            FlowLayout(spacing: 6) {
                ForEach(cars) { car in
                    badgeView(for: car)
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(cars) { car in
                    badgeView(for: car)
                }
            }
        }
    }

    private func badgeView(for car: BusCar) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "bus.fill")
                .font(.caption2)
            Text("\(car.name) \(car.displayTime)")
                .font(.caption.monospacedDigit())
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(
            Capsule()
                .fill(Color.accentColor.opacity(0.12))
        )
        .foregroundStyle(Color.accentColor)
    }
}

// MARK: - Simple FlowLayout for Bus Badges

@available(iOS 16.0, *)
private struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var lineHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX + size.width > maxWidth, currentX > 0 {
                currentX = 0
                currentY += lineHeight + spacing
                lineHeight = 0
            }
            currentX += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }

        return CGSize(width: maxWidth.isFinite ? maxWidth : currentX, height: currentY + lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var currentX = bounds.minX
        var currentY = bounds.minY
        var lineHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX + size.width > bounds.maxX, currentX > bounds.minX {
                currentX = bounds.minX
                currentY += lineHeight + spacing
                lineHeight = 0
            }
            subview.place(at: CGPoint(x: currentX, y: currentY), proposal: ProposedViewSize(size))
            currentX += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
    }
}

#Preview {
    ContentView(viewModel: BusViewModel())
}
