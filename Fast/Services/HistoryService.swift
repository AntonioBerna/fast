import Foundation

enum HistoryServiceError: Error, LocalizedError {
    case applicationSupportUnavailable

    var errorDescription: String? {
        switch self {
        case .applicationSupportUnavailable:
            "Unable to locate Application Support."
        }
    }
}

actor HistoryService {
    private let fileManager: FileManager
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init(fileManager: FileManager = .default) {
        self.fileManager = fileManager

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        self.encoder = encoder

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        self.decoder = decoder
    }

    func loadRecords() throws -> [SpeedTestRecord] {
        let url = try historyFileURL()
        guard fileManager.fileExists(atPath: url.path) else {
            return []
        }

        let data = try Data(contentsOf: url)
        let records = try decoder.decode([SpeedTestRecord].self, from: data)
        return records.sorted { $0.date > $1.date }
    }

    func append(_ record: SpeedTestRecord) throws -> [SpeedTestRecord] {
        var records = try loadRecords()
        records.insert(record, at: 0)
        try save(records)
        return records
    }

    func save(_ records: [SpeedTestRecord]) throws {
        let url = try historyFileURL()
        let data = try encoder.encode(records.sorted { $0.date > $1.date })
        try data.write(to: url, options: [.atomic])
    }

    func deleteAllRecords() throws {
        let url = try historyFileURL()
        guard fileManager.fileExists(atPath: url.path) else { return }
        try fileManager.removeItem(at: url)
    }

    private func historyFileURL() throws -> URL {
        guard let applicationSupportURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            throw HistoryServiceError.applicationSupportUnavailable
        }

        let directoryURL = applicationSupportURL.appendingPathComponent("Fast", isDirectory: true)
        try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        return directoryURL.appendingPathComponent("history.json", isDirectory: false)
    }
}
