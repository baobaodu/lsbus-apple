import SwiftUI

// MARK: - Shimmer Effect

struct TransitShimmerModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase: CGFloat = -1.0

    func body(content: Content) -> some View {
        if reduceMotion {
            content.opacity(0.75)
        } else {
            content
                .overlay {
                    GeometryReader { geo in
                        let width = max(geo.size.width, 1)
                        LinearGradient(
                            colors: [
                                .clear,
                                Color.white.opacity(0.45),
                                .clear
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: width * 0.7)
                        .offset(x: phase * width * 1.4)
                    }
                    .allowsHitTesting(false)
                }
                .mask(content)
                .onAppear {
                    phase = -1.0
                    withAnimation(.linear(duration: 1.35).repeatForever(autoreverses: false)) {
                        phase = 1.2
                    }
                }
        }
    }
}

extension View {
    func transitShimmer() -> some View {
        modifier(TransitShimmerModifier())
    }
}

struct SkeletonBlock: View {
    let width: CGFloat?
    let height: CGFloat
    var cornerRadius: CGFloat = 6
    var tint: Color = TransitTheme.surfaceMuted

    init(width: CGFloat? = nil, height: CGFloat, cornerRadius: CGFloat = 6, tint: Color = TransitTheme.surfaceMuted) {
        self.width = width
        self.height = height
        self.cornerRadius = cornerRadius
        self.tint = tint
    }

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(tint)
            .frame(width: width, height: height)
            .transitShimmer()
    }
}

// MARK: - Direction Switcher Skeleton

struct DirectionSwitcherSkeletonView: View {
    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<2, id: \.self) { idx in
                VStack(spacing: 8) {
                    SkeletonBlock(width: idx == 0 ? 92 : 104, height: 15, cornerRadius: 5)
                        .padding(.top, 7)

                    ZStack {
                        Rectangle()
                            .fill(Color.clear)
                            .frame(height: 2.5)
                        if idx == 0 {
                            Capsule()
                                .fill(TransitTheme.routePine.opacity(0.35))
                                .frame(width: 44, height: 2.5)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 8)
    }
}

// MARK: - Route Diagram Skeleton with Gliding Transit Signal

struct RouteDiagramSkeletonView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scanProgress: CGFloat = 0.0

    private struct RowSpec: Identifiable {
        let id: Int
        let nameWidth: CGFloat
        let isWatched: Bool
    }

    private let rows: [RowSpec] = [
        RowSpec(id: 0, nameWidth: 96, isWatched: false),
        RowSpec(id: 1, nameWidth: 118, isWatched: false),
        RowSpec(id: 2, nameWidth: 82, isWatched: false),
        RowSpec(id: 3, nameWidth: 108, isWatched: false),
        RowSpec(id: 4, nameWidth: 104, isWatched: true),
        RowSpec(id: 5, nameWidth: 88, isWatched: true),
        RowSpec(id: 6, nameWidth: 126, isWatched: false),
        RowSpec(id: 7, nameWidth: 92, isWatched: false),
        RowSpec(id: 8, nameWidth: 78, isWatched: false),
        RowSpec(id: 9, nameWidth: 112, isWatched: false)
    ]

    var body: some View {
        ScrollView(showsIndicators: false) {
            ZStack(alignment: .topLeading) {
                VStack(spacing: 0) {
                    ForEach(rows) { row in
                        skeletonRow(row)
                    }
                }
                .padding(.vertical, 12)

                // Gliding bus scanner beacon along the vertical route spine
                if !reduceMotion {
                    GeometryReader { geo in
                        let travelHeight = max(geo.size.height - 64, 1)
                        let yPos = 24 + scanProgress * travelHeight

                        ZStack {
                            Circle()
                                .fill(TransitTheme.routePine.opacity(0.22))
                                .frame(width: 24, height: 24)
                            Circle()
                                .fill(TransitTheme.routePine)
                                .frame(width: 14, height: 14)
                            Image(systemName: "bus.fill")
                                .font(.system(size: 7.5, weight: .bold))
                                .foregroundStyle(.white)
                        }
                        .position(x: 12 + TransitTheme.gutterWidth / 2, y: yPos)
                    }
                    .allowsHitTesting(false)
                }
            }
            .background(TransitTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(TransitTheme.hairline, lineWidth: 1)
            )
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 44)
        }
        .ignoresSafeArea(edges: .bottom)
        .disabled(true)
        .onAppear {
            guard !reduceMotion else { return }
            scanProgress = 0
            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
                scanProgress = 1
            }
        }
    }

    private func skeletonRow(_ row: RowSpec) -> some View {
        let isFirst = row.id == 0
        let isLast = row.id == rows.count - 1

        return HStack(alignment: .center, spacing: 10) {
            // Route spine & stop node
            ZStack {
                VStack(spacing: 0) {
                    Rectangle()
                        .fill(isFirst ? Color.clear : TransitTheme.routePine.opacity(0.24))
                        .frame(width: TransitTheme.spineWidth)
                    Rectangle()
                        .fill(isLast ? Color.clear : TransitTheme.routePine.opacity(0.24))
                        .frame(width: TransitTheme.spineWidth)
                }

                if row.isWatched {
                    Circle()
                        .fill(TransitTheme.surface)
                        .frame(width: 13, height: 13)
                        .overlay(
                            Circle()
                                .stroke(TransitTheme.watchedCrimson.opacity(0.35), lineWidth: 3)
                        )
                } else {
                    Circle()
                        .fill(TransitTheme.surface)
                        .frame(width: 10, height: 10)
                        .overlay(
                            Circle()
                                .stroke(TransitTheme.routePine.opacity(0.32), lineWidth: 2.5)
                        )
                }
            }
            .frame(width: TransitTheme.gutterWidth)

            HStack(alignment: .center, spacing: 10) {
                SkeletonBlock(
                    width: row.nameWidth,
                    height: row.isWatched ? 16 : 15,
                    cornerRadius: 6,
                    tint: row.isWatched ? TransitTheme.watchedCrimson.opacity(0.12) : TransitTheme.surfaceMuted
                )

                Spacer(minLength: 8)

                if row.isWatched {
                    VStack(alignment: .trailing, spacing: 5) {
                        SkeletonBlock(
                            width: 42,
                            height: 18,
                            cornerRadius: 5,
                            tint: TransitTheme.watchedCrimson.opacity(0.12)
                        )
                        SkeletonBlock(
                            width: 54,
                            height: 11,
                            cornerRadius: 4,
                            tint: TransitTheme.watchedCrimson.opacity(0.09)
                        )
                    }
                }
            }
            .padding(.vertical, row.isWatched ? 14 : 12)
            .padding(.horizontal, 12)
            .background(
                Group {
                    if row.isWatched {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(TransitTheme.watchedCrimsonSoft.opacity(0.75))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(TransitTheme.watchedCrimson.opacity(0.12), lineWidth: 1)
                            )
                    }
                }
            )
            .padding(.vertical, row.isWatched ? 3 : 0)
        }
        .padding(.leading, 12)
        .padding(.trailing, 14)
    }
}

// MARK: - Timetable Sheet Skeleton

struct TimetableSkeletonView: View {
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 8) {
                        SkeletonBlock(width: 84, height: 12, cornerRadius: 4)
                        SkeletonBlock(width: 132, height: 26, cornerRadius: 7)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 6) {
                        SkeletonBlock(width: 52, height: 14, cornerRadius: 4)
                        SkeletonBlock(width: 64, height: 12, cornerRadius: 4)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 14)
                .background(TransitTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(TransitTheme.hairline, lineWidth: 1)
                )

                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(0..<16, id: \.self) { _ in
                        SkeletonBlock(height: 46, cornerRadius: 10, tint: TransitTheme.surfaceMuted)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
        }
        .disabled(true)
    }
}
