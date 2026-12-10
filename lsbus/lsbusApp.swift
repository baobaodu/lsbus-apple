import SwiftUI

@main
struct lsbusApp: App {
    @StateObject private var viewModel = BusViewModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView(viewModel: viewModel)
                .task {
                    await viewModel.loadLineAndCars()
                    viewModel.startAutoRefresh()
                }
                .onChange(of: scenePhase) { newPhase in
                    switch newPhase {
                    case .active:
                        viewModel.startAutoRefresh()
                        Task {
                            if viewModel.segments.isEmpty {
                                await viewModel.loadLineAndCars()
                            } else {
                                await viewModel.refreshCars(force: true)
                            }
                        }
                    case .inactive, .background:
                        viewModel.stopAutoRefresh()
                    @unknown default:
                        break
                    }
                }
        }
    }
}
