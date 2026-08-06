import Combine
import Foundation
import UserNotifications

enum SpeedTestViewState: Equatable {
    case idle
    case testing
    case success
    case failure
}

@MainActor
final class DashboardViewModel: ObservableObject {
    @Published private(set) var state: SpeedTestViewState = .idle
    @Published private(set) var latestResult: SpeedTestResult?
    @Published private(set) var records: [SpeedTestRecord] = []
    @Published private(set) var errorMessage: String?
    @Published private(set) var currentProgress: SpeedTestProgress?
    @Published var selectedHistoryMetric: HistoryMetric = .download

    @Published var runUploadTest: Bool {
        didSet {
            defaults.set(runUploadTest, forKey: SettingKeys.runUploadTest)
        }
    }

    @Published var saveHistory: Bool {
        didSet {
            defaults.set(saveHistory, forKey: SettingKeys.saveHistory)
        }
    }

    private let fastService: FastService
    private let historyService: HistoryService
    private let defaults: UserDefaults
    private var didLoadHistory = false

    init(
        fastService: FastService = FastService(),
        historyService: HistoryService = HistoryService(),
        defaults: UserDefaults = .standard
    ) {
        self.fastService = fastService
        self.historyService = historyService
        self.defaults = defaults
        self.runUploadTest = defaults.object(forKey: SettingKeys.runUploadTest) as? Bool ?? true
        self.saveHistory = defaults.object(forKey: SettingKeys.saveHistory) as? Bool ?? true
    }

    var isTesting: Bool {
        state == .testing
    }

    var hasDisplayResult: Bool {
        currentProgress != nil || latestResult != nil || latestRecord != nil
    }

    var latestRecord: SpeedTestRecord? {
        records.first
    }

    var displayDownloadSpeed: Double? {
        if isTesting {
            return currentProgress?.downloadSpeed
        }

        return latestResult?.downloadSpeed ?? latestRecord?.downloadSpeed
    }

    var displayUploadSpeed: Double? {
        if isTesting {
            return currentProgress?.uploadSpeed
        }

        if let latestResult {
            return latestResult.uploadSpeed
        } else {
            return latestRecord?.uploadSpeed
        }
    }

    var displayLatency: Double? {
        if isTesting {
            return nil
        }

        return latestResult?.latency ?? latestRecord?.latency
    }

    var displayBufferBloat: Double? {
        if isTesting {
            return nil
        }

        return latestResult?.bufferBloat ?? latestRecord?.bufferBloat
    }

    var displayServer: String? {
        if isTesting {
            return nil
        }

        return latestResult?.primaryServer ?? latestRecord?.server
    }

    var displayUserLocation: String? {
        if isTesting {
            return nil
        }

        return latestResult?.userLocation ?? latestRecord?.userLocation
    }

    var displayUserIp: String? {
        if isTesting {
            return nil
        }

        return latestResult?.userIp ?? latestRecord?.userIp
    }

    var displayPrimarySpeed: Double? {
        if currentProgress?.phase == .upload {
            return displayUploadSpeed
        }

        return displayDownloadSpeed
    }

    var displayPrimaryTitle: String {
        currentProgress?.phase == .upload ? "Upload" : "Download"
    }

    func loadHistory() async {
        guard !didLoadHistory else { return }
        didLoadHistory = true

        do {
            records = try await historyService.loadRecords()
        } catch {
            print("Unable to load history: \(error.localizedDescription)")
        }
    }

    func runSpeedTest() async {
        guard !isTesting else { return }

        state = .testing
        errorMessage = nil
        currentProgress = nil

        do {
            let result = try await fastService.runSpeedTest(includeUpload: runUploadTest) { [weak self] progress in
                Task { @MainActor in
                    self?.currentProgress = progress
                }
            }
            latestResult = result
            currentProgress = nil
            state = .success
            notifySpeedTestFinished(result)

            guard saveHistory else { return }

            let record = SpeedTestRecord(result: result)
            records = try await historyService.append(record)
        } catch {
            currentProgress = nil
            state = .failure
            errorMessage = userFacingMessage(for: error)
            notifySpeedTestFailed(errorMessage ?? "Unable to complete the test.")
            print("Speed test failed: \(error.localizedDescription)")
        }
    }

    func clearHistory() async {
        do {
            try await historyService.deleteAllRecords()
            records = []
        } catch {
            errorMessage = "Unable to clear history."
            print("Unable to clear history: \(error.localizedDescription)")
        }
    }

    private func userFacingMessage(for error: Error) -> String {
        if case FastServiceError.binaryNotFound = error {
            return "The bundled fast executable could not be found."
        }

        if case FastServiceError.binaryNotExecutable(_) = error {
            return "The bundled fast executable is not executable."
        }

        if case FastServiceError.invalidJSON(_) = error {
            return "The speed test completed, but the result could not be read."
        }

        return "Unable to complete the test. Please check your internet connection and try again."
    }

    private func notifySpeedTestFinished(_ result: SpeedTestResult) {
        let download = result.downloadSpeed.formatted(.number.precision(.fractionLength(1)))
        let body: String

        if let uploadSpeed = result.uploadSpeed {
            let upload = uploadSpeed.formatted(.number.precision(.fractionLength(1)))
            body = "Download \(download) Mbps, upload \(upload) Mbps"
        } else {
            body = "Download \(download) Mbps"
        }

        sendSystemNotification(title: "Fast test complete", body: body)
    }

    private func notifySpeedTestFailed(_ message: String) {
        sendSystemNotification(title: "Fast test failed", body: message)
    }

    private func sendSystemNotification(title: String, body: String) {
        Task {
            let center = UNUserNotificationCenter.current()
            let settings = await center.notificationSettings()
            let canNotify: Bool

            switch settings.authorizationStatus {
            case .authorized, .provisional:
                canNotify = true
            case .notDetermined:
                canNotify = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
            default:
                canNotify = false
            }

            guard canNotify else { return }

            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default

            let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
            try? await center.add(request)
        }
    }
}

private enum SettingKeys {
    static let runUploadTest = "settings.runUploadTest"
    static let saveHistory = "settings.saveHistory"
}
