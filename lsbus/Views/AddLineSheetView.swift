import SwiftUI
import UniformTypeIdentifiers

struct AddLineSheetView: View {
    @ObservedObject var viewModel: BusViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var searchText: String = ""
    @State private var isReordering: Bool = false
    @State private var draggingLine: BusLine?
    @State private var showingResetConfirm: Bool = false

    private var filteredRoutes: [BusRouteCatalogItem] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return viewModel.allRoutes }
        return viewModel.allRoutes.filter { item in
            item.name.localizedCaseInsensitiveContains(query)
                || item.routeId.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            if !isReordering {
                searchBar
            }
            Divider().overlay(TransitTheme.hairline)
            contentBody
        }
        .background(TransitTheme.canvas.ignoresSafeArea())
        .task {
            await viewModel.loadAllRoutes()
        }
        .alert("恢复默认线路？", isPresented: $showingResetConfirm) {
            Button("取消", role: .cancel) {}
            Button("恢复默认", role: .destructive) {
                withAnimation(.easeInOut(duration: 0.2)) {
                    viewModel.resetLinesToPresets()
                }
            }
        } message: {
            Text("将清空当前自定义线路及排序，恢复为初始默认线路。")
        }
    }

    // MARK: - Header & Search

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(isReordering ? "拖拽调整线路顺序" : "管理公交线路")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(TransitTheme.inkPrimary)

                let subtitle: String = {
                    if isReordering {
                        return "按住右侧三条杠上下拖拽，支持滚动"
                    }
                    return viewModel.allRoutes.isEmpty
                        ? "已添加 \(viewModel.lines.count) 条常用线路"
                        : "已添加 \(viewModel.lines.count) 条 · 共 \(viewModel.allRoutes.count) 条可查线路"
                }()
                Text(subtitle)
                    .font(.system(size: 12, weight: .medium).monospacedDigit())
                    .foregroundStyle(TransitTheme.inkTertiary)
            }

            Spacer()

            if isReordering {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isReordering = false
                    }
                } label: {
                    Text("完成")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(
                            Capsule()
                                .fill(TransitTheme.routePine)
                        )
                }
                .buttonStyle(.plain)
            } else {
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
                .accessibilityLabel("关闭线路管理")
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 18)
        .padding(.bottom, isReordering ? 14 : 10)
        .background(TransitTheme.surface)
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(TransitTheme.inkTertiary)

            TextField("搜索线路名，如 201、340、Y5", text: $searchText)
                .font(.system(size: 14.5))
                .foregroundStyle(TransitTheme.inkPrimary)
                .submitLabel(.search)
                .autocorrectionDisabled()

            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 15))
                        .foregroundStyle(TransitTheme.inkTertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("清除搜索内容")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(TransitTheme.surfaceMuted)
        )
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .background(TransitTheme.surface)
    }

    // MARK: - Body

    @ViewBuilder
    private var contentBody: some View {
        if isReordering && viewModel.lines.count > 1 {
            reorderableLinesList
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        addedLinesCard
                    }

                    allRoutesCard
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            }
        }
    }

    private var addedLinesCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("我的线路")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(TransitTheme.inkPrimary)

                Spacer()

                Button("恢复默认") {
                    showingResetConfirm = true
                }
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(TransitTheme.inkSecondary)
                .buttonStyle(.plain)

                if viewModel.lines.count > 1 {
                    Button("拖拽排序") {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            isReordering = true
                        }
                    }
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(TransitTheme.routePine)
                    .buttonStyle(.plain)
                }
            }

            Text(viewModel.lines.count > 1 ? "点击切换，长按拖拽调序，点 × 移除" : "点击切换线路")
                .font(.system(size: 11.5))
                .foregroundStyle(TransitTheme.inkTertiary)

            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 102), spacing: 8)],
                alignment: .leading,
                spacing: 8
            ) {
                ForEach(viewModel.lines) { line in
                    let isSelected = line.code == viewModel.selectedLineCode
                    HStack(spacing: 4) {
                        Button {
                            viewModel.selectLine(line.code)
                            dismiss()
                        } label: {
                            Text(line.name)
                                .font(.system(size: 13, weight: isSelected ? .bold : .semibold, design: .rounded))
                                .foregroundStyle(isSelected ? Color.white : TransitTheme.inkPrimary)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(.plain)

                        if viewModel.lines.count > 1 {
                            Button {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    viewModel.removeLine(routeId: line.routeId)
                                }
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(isSelected ? Color.white.opacity(0.85) : TransitTheme.inkTertiary)
                                    .padding(4)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("移除\(line.name)")
                        }
                    }
                    .padding(.leading, 10)
                    .padding(.trailing, 6)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(isSelected ? TransitTheme.routePine : TransitTheme.surfaceMuted)
                    )
                    .opacity(draggingLine?.code == line.code ? 0.55 : 1.0)
                    .onDrag {
                        draggingLine = line
                        return NSItemProvider(object: line.code as NSString)
                    }
                    .onDrop(
                        of: [UTType.text],
                        delegate: LineChipDropDelegate(
                            targetLine: line,
                            draggingLine: $draggingLine,
                            viewModel: viewModel
                        )
                    )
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

    @ViewBuilder
    private var reorderableLinesList: some View {
        let listView = List {
            ForEach(viewModel.lines) { line in
                HStack(spacing: 10) {
                    Image(systemName: "bus.fill")
                        .font(.system(size: 12.5))
                        .foregroundStyle(line.code == viewModel.selectedLineCode ? TransitTheme.routePine : TransitTheme.inkTertiary)
                    Text(line.name)
                        .font(.system(size: 15, weight: line.code == viewModel.selectedLineCode ? .bold : .medium, design: .rounded))
                        .foregroundStyle(TransitTheme.inkPrimary)
                    Spacer()
                }
                .padding(.vertical, 4)
                .deleteDisabled(true)
                .listRowBackground(TransitTheme.surface)
            }
            .onMove { source, destination in
                viewModel.moveLines(fromOffsets: source, toOffset: destination)
            }
        }
        .listStyle(.insetGrouped)
        .environment(\.editMode, .constant(.active))

        if #available(iOS 16.0, *) {
            listView
                .scrollContentBackground(.hidden)
        } else {
            listView
        }
    }

    private var allRoutesCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "全部线路" : "搜索结果")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(TransitTheme.inkPrimary)

                Spacer()

                if !filteredRoutes.isEmpty {
                    Text("\(filteredRoutes.count) 条")
                        .font(.system(size: 12, weight: .medium).monospacedDigit())
                        .foregroundStyle(TransitTheme.inkTertiary)
                }
            }

            if viewModel.isLoadingAllRoutes && viewModel.allRoutes.isEmpty {
                HStack(spacing: 10) {
                    ProgressView()
                        .tint(TransitTheme.routePine)
                    Text("正在获取全部公交线路...")
                        .font(.system(size: 13.5))
                        .foregroundStyle(TransitTheme.inkSecondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 28)
            } else if let error = viewModel.allRoutesError, viewModel.allRoutes.isEmpty {
                VStack(spacing: 10) {
                    Text(error)
                        .font(.system(size: 13))
                        .foregroundStyle(TransitTheme.inkSecondary)
                    Button("重新加载") {
                        Task { await viewModel.loadAllRoutes(force: true) }
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(TransitTheme.routePine)
                    )
                    .buttonStyle(.plain)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
            } else if filteredRoutes.isEmpty {
                Text("未找到匹配的公交线路")
                    .font(.system(size: 13.5))
                    .foregroundStyle(TransitTheme.inkTertiary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 28)
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(Array(filteredRoutes.enumerated()), id: \.element.id) { index, item in
                        let isAdded = viewModel.isLineAdded(routeId: item.routeId)
                        HStack(spacing: 12) {
                            Image(systemName: "bus.fill")
                                .font(.system(size: 12.5))
                                .foregroundStyle(isAdded ? TransitTheme.routePine : TransitTheme.inkTertiary)
                                .frame(width: 24, height: 24)
                                .background(
                                    Circle()
                                        .fill(isAdded ? TransitTheme.routePineSoft : TransitTheme.surfaceMuted)
                                )

                            Text(item.name)
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(TransitTheme.inkPrimary)
                                .lineLimit(1)

                            Spacer()

                            if isAdded {
                                Button {
                                    viewModel.addLine(item, selectImmediately: true)
                                    dismiss()
                                } label: {
                                    HStack(spacing: 3) {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 10.5, weight: .bold))
                                        Text("已添加")
                                            .font(.system(size: 12, weight: .semibold))
                                    }
                                    .foregroundStyle(TransitTheme.routePine)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(
                                        Capsule()
                                            .fill(TransitTheme.routePineSoft)
                                    )
                                }
                                .buttonStyle(.plain)
                            } else {
                                Button {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        viewModel.addLine(item, selectImmediately: false)
                                    }
                                } label: {
                                    HStack(spacing: 3) {
                                        Image(systemName: "plus")
                                            .font(.system(size: 10.5, weight: .bold))
                                        Text("添加")
                                            .font(.system(size: 12, weight: .semibold))
                                    }
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 5)
                                    .background(
                                        Capsule()
                                            .fill(TransitTheme.routePine)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            if isAdded {
                                viewModel.addLine(item, selectImmediately: true)
                                dismiss()
                            } else {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    viewModel.addLine(item, selectImmediately: false)
                                }
                            }
                        }

                        if index < filteredRoutes.count - 1 {
                            Divider().overlay(TransitTheme.hairline)
                        }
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
}

private struct LineChipDropDelegate: DropDelegate {
    let targetLine: BusLine
    @Binding var draggingLine: BusLine?
    let viewModel: BusViewModel

    func dropEntered(info: DropInfo) {
        guard let draggingLine,
              draggingLine.code != targetLine.code,
              let fromIndex = viewModel.lines.firstIndex(where: { $0.code == draggingLine.code }),
              let toIndex = viewModel.lines.firstIndex(where: { $0.code == targetLine.code }) else {
            return
        }
        withAnimation(.easeInOut(duration: 0.2)) {
            viewModel.moveLine(from: fromIndex, to: toIndex)
        }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        draggingLine = nil
        return true
    }
}
