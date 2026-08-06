import Combine
import Foundation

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
        latestResult != nil || latestRecord != nil
    }

    var latestRecord: SpeedTestRecord? {
        records.first
    }

    var displayDownloadSpeed: Double? {
        latestResult?.downloadSpeed ?? latestRecord?.downloadSpeed
    }

    var displayUploadSpeed: Double? {
        if let latestResult {
            latestResult.uploadSpeed
        } else {
            latestRecord?.uploadSpeed
        }
    }

    var displayLatency: Double? {
        latestResult?.latency ?? latestRecord?.latency
    }

    var displayBufferBloat: Double? {
        latestResult?.bufferBloat ?? latestRecord?.bufferBloat
    }

    var displayServer: String? {
        latestResult?.primaryServer ?? latestRecord?.server
    }

    var displayUserLocation: String? {
        latestResult?.userLocation ?? latestRecord?.userLocation
    }

    var displayUserIp: String? {
        latestResult?.userIp ?? latestRecord?.userIp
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

        do {
            let result = try await fastService.runSpeedTest(includeUpload: runUploadTest)
            latestResult = result
            state = .success

            guard saveHistory else { return }

            let record = SpeedTestRecord(result: result)
            records = try await historyService.append(record)
        } catch {
            state = .failure
            errorMessage = userFacingMessage(for: error)
            print("Speed test failed: \(error.localizedDescription)")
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
}

private enum SettingKeys {
    static let runUploadTest = "settings.runUploadTest"
    static let saveHistory = "settings.saveHistory"
}
