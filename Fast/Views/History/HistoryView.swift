import Charts
import SwiftUI

struct HistoryView: View {
    @EnvironmentObject private var viewModel: DashboardViewModel
    @State private var selectedRecordID: SpeedTestRecord.ID?

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            header

            if viewModel.records.isEmpty {
                emptyState
            } else {
                chartCard
                historyContent
            }
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(nsColor: .windowBackgroundColor))
        .navigationTitle("History")
        .onAppear {
            selectMostRecentIfNeeded()
        }
        .onChange(of: viewModel.records) { _ in
            selectMostRecentIfNeeded()
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 6) {
                Text("History")
                    .font(.largeTitle)
                    .fontWeight(.semibold)

                Text("Completed tests are saved locally in Application Support.")
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Picker("Metric", selection: $viewModel.selectedHistoryMetric) {
                ForEach(HistoryMetric.allCases) { metric in
                    Text(metric.title).tag(metric)
                }
            }
            .pickerStyle(.segmented)
            .frame(width: 260)
        }
    }

    private var chartCard: some View {
        Chart(chartRecords) { record in
            LineMark(
                x: .value("Date", record.date),
                y: .value(viewModel.selectedHistoryMetric.title, viewModel.selectedHistoryMetric.value(for: record))
            )
            .interpolationMethod(.catmullRom)
            .foregroundStyle(metricColor)

            PointMark(
                x: .value("Date", record.date),
                y: .value(viewModel.selectedHistoryMetric.title, viewModel.selectedHistoryMetric.value(for: record))
            )
            .foregroundStyle(metricColor)
        }
        .chartYAxisLabel(viewModel.selectedHistoryMetric.unit)
        .frame(height: 220)
        .padding(18)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(.quaternary)
        }
    }

    private var historyContent: some View {
        HStack(alignment: .top, spacing: 18) {
            List(selection: $selectedRecordID) {
                ForEach(historySections) { section in
                    Section(section.title) {
                        ForEach(section.records) { record in
                            HistoryRow(record: record)
                                .tag(record.id)
                        }
                    }
                }
            }
            .frame(minWidth: 420)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

            if let selectedRecord {
                RecordDetailView(record: selectedRecord)
                    .frame(width: 300)
            }
        }
        .frame(maxHeight: .infinity)
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 42))
                .foregroundStyle(.secondary)

            Text("No history yet")
                .font(.title3)
                .fontWeight(.semibold)

            Text("Run a speed test from the Dashboard to create the first record.")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var chartRecords: [SpeedTestRecord] {
        viewModel.records.sorted { $0.date < $1.date }
    }

    private var historySections: [HistorySection] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: viewModel.records) { record in
            calendar.startOfDay(for: record.date)
        }

        return grouped
            .map { day, records in
                HistorySection(day: day, records: records.sorted { $0.date > $1.date })
            }
            .sorted { $0.day > $1.day }
    }

    private var selectedRecord: SpeedTestRecord? {
        guard let selectedRecordID else { return nil }
        return viewModel.records.first { $0.id == selectedRecordID }
    }

    private var metricColor: Color {
        switch viewModel.selectedHistoryMetric {
        case .download:
            .blue
        case .upload:
            .green
        case .ping:
            .orange
        }
    }

    private func selectMostRecentIfNeeded() {
        guard selectedRecordID == nil || selectedRecord == nil else { return }
        selectedRecordID = viewModel.records.first?.id
    }
}

private struct HistorySection: Identifiable {
    let day: Date
    let records: [SpeedTestRecord]

    var id: Date { day }

    var title: String {
        if Calendar.current.isDateInToday(day) {
            return "Today"
        }

        return day.formatted(date: .abbreviated, time: .omitted)
    }
}

private struct HistoryRow: View {
    let record: SpeedTestRecord

    var body: some View {
        HStack(spacing: 14) {
            Text(record.date.formatted(date: .omitted, time: .shortened))
                .frame(width: 52, alignment: .leading)
                .foregroundStyle(.secondary)

            Spacer()

            Label(formattedSpeed(record.downloadSpeed), systemImage: "arrow.down")
                .foregroundStyle(.blue)
                .frame(width: 96, alignment: .trailing)

            Label(formattedSpeed(record.uploadSpeed), systemImage: "arrow.up")
                .foregroundStyle(.green)
                .frame(width: 86, alignment: .trailing)

            Text("\(formattedLatency(record.latency)) ms")
                .monospacedDigit()
                .frame(width: 56, alignment: .trailing)
        }
        .font(.callout)
        .padding(.vertical, 4)
    }

    private func formattedSpeed(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(1)))
    }

    private func formattedLatency(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0)))
    }
}

private struct RecordDetailView: View {
    let record: SpeedTestRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Details")
                .font(.headline)

            detail("Date", record.date.formatted(date: .abbreviated, time: .shortened))
            detail("Download", "\(formatted(record.downloadSpeed, digits: 1)) Mbps")
            detail("Upload", "\(formatted(record.uploadSpeed, digits: 1)) Mbps")
            detail("Ping", "\(formatted(record.latency, digits: 0)) ms")
            detail("Loaded Ping", "\(formatted(record.bufferBloat, digits: 0)) ms")
            detail("Server", record.server)
            detail("Client", record.userLocation)
            detail("IP", record.userIp)

            Spacer()
        }
        .padding(18)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(.quaternary)
        }
    }

    private func detail(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)

            Text(value)
                .font(.callout)
                .lineLimit(2)
                .truncationMode(.middle)
        }
    }

    private func formatted(_ value: Double, digits: Int) -> String {
        value.formatted(.number.precision(.fractionLength(digits)))
    }
}
