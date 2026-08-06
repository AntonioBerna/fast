import Foundation

struct SpeedTestResult: Codable, Equatable {
    let downloadSpeed: Double
    let downloadUnit: String
    let downloaded: Double
    let uploadSpeed: Double?
    let uploadUnit: String?
    let uploaded: Double?
    let latency: Double
    let bufferBloat: Double
    let userLocation: String
    let userIp: String
    let serverLocations: [String]

    var primaryServer: String {
        serverLocations.first ?? "Unknown"
    }
}
