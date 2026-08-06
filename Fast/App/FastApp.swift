import AppKit
import SwiftUI

@main
struct FastApp: App {
    @StateObject private var viewModel = DashboardViewModel()

    var body: some Scene {
        WindowGroup("Fast", id: "main") {
            RootView()
                .environmentObject(viewModel)
                .frame(minWidth: 980, minHeight: 680)
        }
        .defaultSize(width: 1080, height: 740)

        MenuBarExtra {
            FastMenuBarView()
                .environmentObject(viewModel)
        } label: {
            if viewModel.isTesting {
                Label("Testing", systemImage: "speedometer")
            } else if let downloadSpeed = viewModel.displayDownloadSpeed {
                Label("\(Int(downloadSpeed.rounded())) Mbps", systemImage: "arrow.down.circle.fill")
            } else {
                Label("Fast", systemImage: "speedometer")
            }
        }
    }
}

private enum SidebarDestination: String, CaseIterable, Identifiable {
    case dashboard
    case history
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dashboard:
            "Dashboard"
        case .history:
            "History"
        case .settings:
            "Settings"
        }
    }

    var systemImage: String {
        switch self {
        case .dashboard:
            "speedometer"
        case .history:
            "chart.line.uptrend.xyaxis"
        case .settings:
            "gearshape"
        }
    }
}

private struct RootView: View {
    @EnvironmentObject private var viewModel: DashboardViewModel
    @State private var selection: SidebarDestination? = .dashboard

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                ForEach(SidebarDestination.allCases) { destination in
                    Label(destination.title, systemImage: destination.systemImage)
                        .tag(destination)
                }
            }
            .navigationTitle("Fast")
        } detail: {
            switch selection ?? .dashboard {
            case .dashboard:
                DashboardView()
            case .history:
                HistoryView()
            case .settings:
                SettingsView()
            }
        }
        .task {
            await viewModel.loadHistory()
        }
    }
}

private struct FastMenuBarView: View {
    @Environment(\.openWindow) private var openWindow
    @EnvironmentObject private var viewModel: DashboardViewModel

    var body: some View {
        if let downloadSpeed = viewModel.displayDownloadSpeed {
            Text("↓ \(formatted(downloadSpeed)) Mbps")
                .font(.headline)

            Divider()

            metricRow("Download", value: downloadSpeed, unit: "Mbps")

            if let uploadSpeed = viewModel.displayUploadSpeed {
                metricRow("Upload", value: uploadSpeed, unit: "Mbps")
            }

            if let latency = viewModel.displayLatency {
                metricRow("Ping", value: latency, unit: "ms")
            }

            Divider()
        } else {
            Text("Fast")
                .font(.headline)
            Divider()
        }

        Button(viewModel.isTesting ? "Testing..." : "Run Speed Test") {
            Task {
                await viewModel.runSpeedTest()
            }
        }
        .disabled(viewModel.isTesting)

        Button("Open Fast") {
            openWindow(id: "main")
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    private func metricRow(_ title: String, value: Double, unit: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text("\(formatted(value)) \(unit)")
                .monospacedDigit()
        }
    }

    private func formatted(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0)))
    }
}
