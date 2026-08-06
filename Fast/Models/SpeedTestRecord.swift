import Foundation

struct SpeedTestRecord: Codable, Identifiable, Equatable {
    let id: UUID
    let date: Date
    let downloadSpeed: Double
    let uploadSpeed: Double
    let latency: Double
    let bufferBloat: Double
    let server: String
    let userLocation: String
    let userIp: String

    init(
        id: UUID = UUID(),
        date: Date = Date(),
        downloadSpeed: Double,
        uploadSpeed: Double,
        latency: Double,
        bufferBloat: Double,
        server: String,
        userLocation: String,
        userIp: String
    ) {
        self.id = id
        self.date = date
        self.downloadSpeed = downloadSpeed
        self.uploadSpeed = uploadSpeed
        self.latency = latency
        self.bufferBloat = bufferBloat
        self.server = server
        self.userLocation = userLocation
        self.userIp = userIp
    }

    init(result: SpeedTestResult, date: Date = Date()) {
        self.init(
            date: date,
            downloadSpeed: result.downloadSpeed,
            uploadSpeed: result.uploadSpeed ?? 0,
            latency: result.latency,
            bufferBloat: result.bufferBloat,
            server: result.primaryServer,
            userLocation: result.userLocation,
            userIp: result.userIp
        )
    }
}

enum HistoryMetric: String, CaseIterable, Identifiable {
    case download
    case upload
    case ping

    var id: String { rawValue }

    var title: String {
        switch self {
        case .download:
            "Download"
        case .upload:
            "Upload"
        case .ping:
            "Ping"
        }
    }

    var unit: String {
        switch self {
        case .download, .upload:
            "Mbps"
        case .ping:
            "ms"
        }
    }

    func value(for record: SpeedTestRecord) -> Double {
        switch self {
        case .download:
            record.downloadSpeed
        case .upload:
            record.uploadSpeed
        case .ping:
            record.latency
        }
    }
}
