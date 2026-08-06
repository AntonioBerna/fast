import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var viewModel: DashboardViewModel

    var body: some View {
        Form {
            Section("Speed Test") {
                Toggle("Run upload test", isOn: $viewModel.runUploadTest)
                Toggle("Save history", isOn: $viewModel.saveHistory)
            }

            Section("Planned") {
                FutureSettingRow(title: "Automatic tests", systemImage: "clock.badge")
                FutureSettingRow(title: "Notifications", systemImage: "bell")
                FutureSettingRow(title: "Export", systemImage: "square.and.arrow.up")
                FutureSettingRow(title: "Launch at login", systemImage: "power")
            }
        }
        .formStyle(.grouped)
        .padding(28)
        .frame(maxWidth: 620, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(nsColor: .windowBackgroundColor))
        .navigationTitle("Settings")
    }
}

private struct FutureSettingRow: View {
    let title: String
    let systemImage: String

    var body: some View {
        Label(title, systemImage: systemImage)
            .foregroundStyle(.secondary)
    }
}
