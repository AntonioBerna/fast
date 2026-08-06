import Foundation

enum FastServiceError: Error, LocalizedError {
    case binaryNotFound
    case binaryNotExecutable(String)
    case executionFailed(String)
    case processFailed(status: Int32, stderr: String)
    case invalidJSON(String)

    var errorDescription: String? {
        switch self {
        case .binaryNotFound:
            "The bundled fast executable was not found."
        case .binaryNotExecutable(let path):
            "The bundled fast executable is not executable: \(path)"
        case .executionFailed(let message):
            "Unable to start fast: \(message)"
        case .processFailed(let status, let stderr):
            "fast exited with status \(status). \(stderr)"
        case .invalidJSON(let output):
            "fast returned invalid JSON. Output: \(output)"
        }
    }
}

actor FastService {
    private let bundle: Bundle
    private let fileManager: FileManager
    private let decoder: JSONDecoder

    init(bundle: Bundle = .main, fileManager: FileManager = .default) {
        self.bundle = bundle
        self.fileManager = fileManager
        self.decoder = JSONDecoder()
    }

    func runSpeedTest(includeUpload: Bool = true) async throws -> SpeedTestResult {
        let executableURL = try bundledExecutableURL()
        let stdout = PipeCapture()
        let stderr = PipeCapture()
        let process = Process()

        process.executableURL = executableURL
        process.arguments = includeUpload ? ["--upload", "--json"] : ["--json"]
        process.standardOutput = stdout.pipe
        process.standardError = stderr.pipe

        stdout.start()
        stderr.start()

        let status: Int32
        do {
            status = try await run(process)
        } catch {
            stdout.cancel()
            stderr.cancel()
            throw error
        }

        let outputData = stdout.stop()
        let stderrData = stderr.stop()
        let stderrText = String(data: stderrData, encoding: .utf8) ?? ""

        guard status == 0 else {
            throw FastServiceError.processFailed(status: status, stderr: stderrText.trimmingCharacters(in: .whitespacesAndNewlines))
        }

        #if DEBUG
        if !stderrText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            print("fast stderr: \(stderrText)")
        }
        #endif

        do {
            return try decoder.decode(SpeedTestResult.self, from: outputData)
        } catch {
            let rawOutput = String(data: outputData, encoding: .utf8) ?? "<non-utf8 output>"
            throw FastServiceError.invalidJSON(rawOutput)
        }
    }

    private func bundledExecutableURL() throws -> URL {
        guard let url = bundle.url(forResource: "fast", withExtension: nil) else {
            throw FastServiceError.binaryNotFound
        }

        guard fileManager.isExecutableFile(atPath: url.path) else {
            throw FastServiceError.binaryNotExecutable(url.path)
        }

        return url
    }

    private func run(_ process: Process) async throws -> Int32 {
        try await withCheckedThrowingContinuation { continuation in
            process.terminationHandler = { completedProcess in
                continuation.resume(returning: completedProcess.terminationStatus)
            }

            do {
                try process.run()
            } catch {
                process.terminationHandler = nil
                continuation.resume(throwing: FastServiceError.executionFailed(error.localizedDescription))
            }
        }
    }
}

private final class PipeCapture {
    let pipe = Pipe()

    private let lock = NSLock()
    private var data = Data()

    func start() {
        pipe.fileHandleForReading.readabilityHandler = { [weak self] fileHandle in
            let chunk = fileHandle.availableData
            guard !chunk.isEmpty else { return }
            self?.append(chunk)
        }
    }

    func stop() -> Data {
        pipe.fileHandleForReading.readabilityHandler = nil
        append(pipe.fileHandleForReading.readDataToEndOfFile())

        lock.lock()
        defer { lock.unlock() }
        return data
    }

    func cancel() {
        pipe.fileHandleForReading.readabilityHandler = nil
    }

    private func append(_ chunk: Data) {
        guard !chunk.isEmpty else { return }

        lock.lock()
        data.append(chunk)
        lock.unlock()
    }
}
