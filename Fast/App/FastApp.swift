import AppKit
import SwiftUI
import UserNotifications

private final class FastAppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        UNUserNotificationCenter.current().delegate = self
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }
}

@main
struct FastApp: App {
    @NSApplicationDelegateAdaptor(FastAppDelegate.self) private var appDelegate
    @StateObject private var viewModel = DashboardViewModel()

    var body: some Scene {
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
        .menuBarExtraStyle(.window)
    }
}

private enum PanelSection: String, CaseIterable, Identifiable {
    case overview
    case history
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview:
            "Overview"
        case .history:
            "History"
        case .settings:
            "Settings"
        }
    }

    var systemImage: String {
        switch self {
        case .overview:
            "speedometer"
        case .history:
            "clock.arrow.circlepath"
        case .settings:
            "slider.horizontal.3"
        }
    }
}

private struct FastMenuBarView: View {
    @EnvironmentObject private var viewModel: DashboardViewModel
    @State private var section: PanelSection = .overview
    @State private var isConfirmingHistoryClear = false

    var body: some View {
        VStack(spacing: 0) {
            header

            Divider()

            VStack(spacing: 20) {
                Picker("Section", selection: $section) {
                    ForEach(PanelSection.allCases) { section in
                        Label(section.title, systemImage: section.systemImage)
                            .tag(section)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)

                panelContent
                    .frame(height: 430, alignment: .top)
                    .animation(.easeInOut(duration: 0.2), value: section)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)

            Divider()

            footer
        }
        .frame(width: 430)
        .background(.regularMaterial)
        .task {
            await viewModel.loadHistory()
        }
        .confirmationDialog("Clear history?", isPresented: $isConfirmingHistoryClear, titleVisibility: .visible) {
            Button("Clear History", role: .destructive) {
                Task {
                    await viewModel.clearHistory()
                }
            }

            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Saved speed tests will be removed.")
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(statusColor.opacity(0.14))
                    .frame(width: 34, height: 34)

                Image(systemName: "speedometer")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(statusColor)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("Fast")
                    .font(.headline)

                Text(statusText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            if viewModel.isTesting {
                ProgressView()
                    .controlSize(.small)
                    .transition(.opacity)
            }
        }
        .padding(18)
        .animation(.easeInOut(duration: 0.18), value: viewModel.state)
    }

    @ViewBuilder
    private var panelContent: some View {
        switch section {
        case .overview:
            overviewPanel
                .transition(.opacity.combined(with: .move(edge: .bottom)))
        case .history:
            historyPanel
                .transition(.opacity.combined(with: .move(edge: .bottom)))
        case .settings:
            settingsPanel
                .transition(.opacity.combined(with: .move(edge: .bottom)))
        }
    }

    private var overviewPanel: some View {
        VStack(spacing: 20) {
            CompactGauge(
                speed: viewModel.displayPrimarySpeed ?? 0,
                title: viewModel.displayPrimaryTitle,
                isTesting: viewModel.isTesting,
                hasValue: viewModel.displayPrimarySpeed != nil
            )

            metricsGrid

            if viewModel.state == .failure {
                errorBanner
            }

            Button {
                Task {
                    await viewModel.runSpeedTest()
                }
            } label: {
                Label(viewModel.isTesting ? "Testing..." : "Run Test", systemImage: viewModel.isTesting ? "stopwatch" : "play.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(viewModel.isTesting)
        }
    }

    private var metricsGrid: some View {
        LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: 14),
                GridItem(.flexible(), spacing: 14)
            ],
            spacing: 14
        ) {
            MetricTile(
                title: "Download",
                value: formattedSpeed(viewModel.displayDownloadSpeed),
                unit: "Mbps",
                systemImage: "arrow.down",
                tint: .blue
            )

            MetricTile(
                title: "Upload",
                value: formattedSpeed(viewModel.displayUploadSpeed),
                unit: "Mbps",
                systemImage: "arrow.up",
                tint: .green
            )

            MetricTile(
                title: "Ping",
                value: formattedLatency(viewModel.displayLatency),
                unit: "ms",
                systemImage: "timer",
                tint: .orange
            )

            MetricTile(
                title: "Loaded",
                value: formattedLatency(viewModel.displayBufferBloat),
                unit: "ms",
                systemImage: "waveform.path.ecg",
                tint: .purple
            )
        }
    }

    private var historyPanel: some View {
        Group {
            if viewModel.records.isEmpty {
                EmptyHistoryView()
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(viewModel.records) { record in
                            HistoryCompactRow(record: record)
                        }
                    }
                    .padding(.vertical, 1)
                }
                .scrollIndicators(.visible)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var settingsPanel: some View {
        VStack(spacing: 8) {
            settingToggle("Run upload test", systemImage: "arrow.up.circle", isOn: $viewModel.runUploadTest)
            settingToggle("Save history", systemImage: "clock.arrow.circlepath", isOn: $viewModel.saveHistory)
        }
        .frame(minHeight: 178, alignment: .top)
    }

    private var errorBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)

            Text(viewModel.errorMessage ?? "Unable to complete the test.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)

            Spacer()
        }
        .padding(10)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(.orange.opacity(0.24))
        }
    }

    private var footer: some View {
        HStack {
            Text(viewModel.saveHistory ? "\(viewModel.records.count) saved" : "History off")
                .font(.caption)
                .foregroundStyle(.secondary)
                .monospacedDigit()

            Spacer()

            if section == .history && !viewModel.records.isEmpty {
                Button(role: .destructive) {
                    isConfirmingHistoryClear = true
                } label: {
                    Label("Clear", systemImage: "trash")
                }
                .buttonStyle(.borderless)
            }

            Button {
                NSApp.terminate(nil)
            } label: {
                Label("Quit", systemImage: "power")
            }
            .buttonStyle(.borderless)
            .keyboardShortcut("q")
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
    }

    private var statusText: String {
        if viewModel.isTesting {
            return "\(viewModel.displayPrimaryTitle) testing..."
        }

        if viewModel.state == .failure {
            return "Failed"
        }

        if let downloadSpeed = viewModel.displayDownloadSpeed {
            return "Last \(formattedSpeed(downloadSpeed)) Mbps"
        }

        return "Ready"
    }

    private var statusColor: Color {
        if viewModel.isTesting {
            return .blue
        }

        if viewModel.state == .failure {
            return .orange
        }

        return viewModel.hasDisplayResult ? .green : .secondary
    }

    private func settingToggle(_ title: String, systemImage: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Label(title, systemImage: systemImage)
                .font(.callout)
        }
        .padding(10)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(.quaternary)
        }
    }

    private func formattedSpeed(_ value: Double?) -> String {
        guard let value else { return "--" }
        return value.formatted(.number.precision(.fractionLength(1)))
    }

    private func formattedLatency(_ value: Double?) -> String {
        guard let value else { return "--" }
        return value.formatted(.number.precision(.fractionLength(0)))
    }
}

private struct CompactGauge: View {
    let speed: Double
    let title: String
    let isTesting: Bool
    let hasValue: Bool

    @State private var sweep = false

    private var progress: Double {
        if isTesting && !hasValue {
            return 0.32
        }

        guard hasValue else {
            return 0
        }

        return min(max(speed / 1000, 0.04), 1)
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(.quaternary, lineWidth: 10)

            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    AngularGradient(colors: [.blue, .cyan, .green], center: .center),
                    style: StrokeStyle(lineWidth: 10, lineCap: .round)
                )
                .rotationEffect(.degrees(isTesting && !hasValue && sweep ? 270 : -90))
                .animation(.spring(response: 0.55, dampingFraction: 0.84), value: progress)
                .animation(
                    isTesting && !hasValue
                        ? .linear(duration: 1.15).repeatForever(autoreverses: false)
                        : .easeOut(duration: 0.18),
                    value: sweep
                )

            VStack(spacing: 4) {
                Text(isTesting ? title : "Download")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text(hasValue ? speed.formatted(.number.precision(.fractionLength(1))) : "--")
                    .font(.system(size: 42, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                    .contentTransition(.numericText())

                Text("Mbps")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 184, height: 184)
        .onAppear {
            sweep = isTesting
        }
        .onChange(of: isTesting) { newValue in
            sweep = newValue
        }
    }
}

private struct MetricTile: View {
    let title: String
    let value: String
    let unit: String
    let systemImage: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: systemImage)
                    .foregroundStyle(tint)
                    .frame(width: 16)

                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer(minLength: 0)
            }

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value)
                    .font(.system(size: 24, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                    .contentTransition(.numericText())

                Text(unit)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 78, alignment: .leading)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(tint.opacity(0.22))
        }
    }
}

private struct HistoryCompactRow: View {
    let record: SpeedTestRecord

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(record.date.formatted(date: .omitted, time: .shortened))
                    .font(.callout)
                    .fontWeight(.medium)

                Text(record.date.formatted(date: .abbreviated, time: .omitted))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            metric("arrow.down", record.downloadSpeed, tint: .blue)
            metric("arrow.up", record.uploadSpeed, tint: .green)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(minHeight: 66)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(.quaternary)
        }
    }

    private func metric(_ systemImage: String, _ value: Double, tint: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: systemImage)
                .foregroundStyle(tint)
                .frame(width: 12)

            Text(value.formatted(.number.precision(.fractionLength(0))))
                .monospacedDigit()
                .frame(width: 34, alignment: .trailing)
        }
        .font(.caption)
    }
}

private struct EmptyHistoryView: View {
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 28, weight: .medium))
                .foregroundStyle(.secondary)

            Text("No history")
                .font(.callout)
                .fontWeight(.medium)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 178)
    }
}
