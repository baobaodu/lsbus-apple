import SwiftUI

struct AboutSheetView: View {
    @ObservedObject var viewModel: BusViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var showingResetConfirm: Bool = false

    private var appVersion: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "v\(short) (\(build))"
    }

    private var sortedWatchedStations: [String] {
        viewModel.watchedStationNames.sorted()
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().overlay(TransitTheme.hairline)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    watchedStationsCard
                    privacyCard
                    disclaimerCard
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            }
        }
        .background(TransitTheme.canvas.ignoresSafeArea())
        .alert("恢复默认关注站点？", isPresented: $showingResetConfirm) {
            Button("取消", role: .cancel) {}
            Button("恢复默认", role: .destructive) {
                withAnimation(.easeInOut(duration: 0.2)) {
                    viewModel.resetWatchedStations()
                }
            }
        } message: {
            Text("将覆盖当前自定义的关注站点列表，恢复为初始默认关注站点。")
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("溧水实时公交")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(TransitTheme.inkPrimary)
                Text("版本 \(appVersion)")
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
            .accessibilityLabel("关闭关于页面")
        }
        .padding(.horizontal, 18)
        .padding(.top, 18)
        .padding(.bottom, 12)
        .background(TransitTheme.surface)
    }

    private var watchedStationsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("关注站点", systemImage: "star.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(TransitTheme.inkPrimary)

                Spacer()

                Button("恢复默认") {
                    showingResetConfirm = true
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(TransitTheme.routePine)
                .buttonStyle(.plain)
            }

            Text("在线路图中轻点任意站点即可关注或取消关注，已关注站点会高亮并显示预计到站时间。")
                .font(.system(size: 12.5))
                .foregroundStyle(TransitTheme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)

            if sortedWatchedStations.isEmpty {
                Text("当前暂无关注站点")
                    .font(.system(size: 12.5))
                    .foregroundStyle(TransitTheme.inkTertiary)
                    .padding(.vertical, 4)
            } else {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 96), spacing: 8)],
                    alignment: .leading,
                    spacing: 8
                ) {
                    ForEach(sortedWatchedStations, id: \.self) { name in
                        Button {
                            viewModel.toggleWatchedStation(name)
                        } label: {
                            HStack(spacing: 4) {
                                Text(name)
                                    .font(.system(size: 12.5, weight: .medium))
                                    .lineLimit(1)
                                Image(systemName: "xmark")
                                    .font(.system(size: 9.5, weight: .bold))
                            }
                            .foregroundStyle(TransitTheme.watchedCrimson)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .frame(maxWidth: .infinity)
                            .background(
                                Capsule()
                                    .fill(TransitTheme.watchedCrimsonSoft)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("取消关注\(name)")
                    }
                }
            }
        }
        .padding(14)
        .background(TransitTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(TransitTheme.hairline, lineWidth: 1)
        )
    }

    private var privacyCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("隐私说明", systemImage: "hand.raised.fill")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(TransitTheme.inkPrimary)

            Text("本应用无需登录、不请求定位权限，也不会收集或向第三方上传您的任何个人身份信息。您选择的线路、方向及关注站点仅保存在本机存储中。")
                .font(.system(size: 12.5))
                .foregroundStyle(TransitTheme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(TransitTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(TransitTheme.hairline, lineWidth: 1)
        )
    }

    private var disclaimerCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("数据来源与免责声明", systemImage: "info.circle.fill")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(TransitTheme.inkPrimary)

            Text("本应用为独立开发的非官方公共交通辅助查询工具，不隶属或代表任何公交运营公司。实时车辆位置及计划发车时刻来自公开公交调度查询服务，受网络和实际路况影响可能存在延迟，请以现场车辆运行为准。")
                .font(.system(size: 12.5))
                .foregroundStyle(TransitTheme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(TransitTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(TransitTheme.hairline, lineWidth: 1)
        )
    }
}
