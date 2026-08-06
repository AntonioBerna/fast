import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var viewModel: DashboardViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                header

                SpeedGaugeView(
                    speed: viewModel.displayDownloadSpeed ?? 0,
                    unit: "Mbps",
                    isTesting: viewModel.isTesting,
                    hasValue: viewModel.hasDisplayResult
                )
                .frame(width: 300, height: 300)

                metricsGrid

                connectionDetails

                if viewModel.state == .failure {
                    failureCard
                }

                startButton
            }
            .padding(32)
            .frame(maxWidth: 860)
            .frame(maxWidth: .infinity)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .navigationTitle("Dashboard")
    }

    private var header: some View {
        VStack(spacing: 8) {
            Text("Fast")
                .font(.system(size: 34, weight: .semibold, design: .rounded))

            Text(viewModel.isTesting ? "Running download and upload test…" : "Network speed test powered by the bundled fast engine.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    private var metricsGrid: some View {
        LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: 16),
                GridItem(.flexible(), spacing: 16)
            ],
            spacing: 16
        ) {
            MetricCard(
                title: "Download",
                value: formattedSpeed(viewModel.displayDownloadSpeed),
                unit: "Mbps",
                systemImage: "arrow.down",
                tint: .blue
            )

            MetricCard(
                title: "Upload",
                value: formattedSpeed(viewModel.displayUploadSpeed),
                unit: "Mbps",
                systemImage: "arrow.up",
                tint: .green
            )

            MetricCard(
                title: "Ping",
                value: formattedLatency(viewModel.displayLatency),
                unit: "ms",
                systemImage: "timer",
                tint: .orange
            )

            MetricCard(
                title: "Loaded Ping",
                value: formattedLatency(viewModel.displayBufferBloat),
                unit: "ms",
                systemImage: "waveform.path.ecg",
                tint: .purple
            )
        }
    }

    private var connectionDetails: some View {
        VStack(spacing: 12) {
            DetailRow(title: "Server", value: viewModel.displayServer ?? "—", systemImage: "server.rack")
            DetailRow(title: "Client", value: viewModel.displayUserLocation ?? "—", systemImage: "location")
            DetailRow(title: "IP", value: viewModel.displayUserIp ?? "—", systemImage: "network")
        }
        .padding(18)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(.quaternary)
        }
    }

    private var failureCard: some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.title2)
                .foregroundStyle(.orange)

            Text("Speed test failed")
                .font(.headline)

            Text(viewModel.errorMessage ?? "Unable to complete the test. Please check your internet connection and try again.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button("Try Again") {
                Task {
                    await viewModel.runSpeedTest()
                }
            }
            .disabled(viewModel.isTesting)
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(.orange.opacity(0.25))
        }
    }

    private var startButton: some View {
        Button {
            Task {
                await viewModel.runSpeedTest()
            }
        } label: {
            HStack(spacing: 10) {
                if viewModel.isTesting {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Image(systemName: "play.fill")
                }

                Text(viewModel.isTesting ? "Testing..." : "Start Test")
            }
            .frame(minWidth: 160)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(viewModel.isTesting)
    }

    private func formattedSpeed(_ value: Double?) -> String {
        guard let value else { return "—" }
        return value.formatted(.number.precision(.fractionLength(1)))
    }

    private func formattedLatency(_ value: Double?) -> String {
        guard let value else { return "—" }
        return value.formatted(.number.precision(.fractionLength(0)))
    }
}

private struct DetailRow: View {
    let title: String
    let value: String
    let systemImage: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .foregroundStyle(.secondary)
                .frame(width: 22)

            Text(title)
                .foregroundStyle(.secondary)

            Spacer()

            Text(value)
                .fontWeight(.medium)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .font(.callout)
    }
}
