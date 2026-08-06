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

struct SpeedTestProgress: Equatable, Sendable {
    enum Phase: String, Sendable {
        case download
        case upload
        case done
    }

    let phase: Phase
    let downloadSpeed: Double?
    let uploadSpeed: Double?

    init?(line: String) {
        let parts = line.split(separator: " ")
        guard parts.count == 4,
              parts[0] == "FAST_PROGRESS",
              let phase = Phase(rawValue: String(parts[1])),
              let downloadSpeed = Double(parts[2]),
              let uploadSpeed = Double(parts[3])
        else {
            return nil
        }

        self.phase = phase
        self.downloadSpeed = downloadSpeed > 0 ? downloadSpeed : nil
        self.uploadSpeed = uploadSpeed > 0 ? uploadSpeed : nil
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

    func runSpeedTest(
        includeUpload: Bool = true,
        onProgress: (@Sendable (SpeedTestProgress) -> Void)? = nil
    ) async throws -> SpeedTestResult {
        let executableURL = try bundledExecutableURL()
        let stdout = PipeCapture()
        let stderr = PipeCapture { line in
            guard let progress = SpeedTestProgress(line: line) else { return }
            onProgress?(progress)
        }
        let process = Process()
        var arguments = includeUpload ? ["--upload", "--json"] : ["--json"]

        if onProgress != nil {
            arguments.append("--progress")
        }
        process.executableURL = executableURL
        process.arguments = arguments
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
        let diagnosticStderrText = diagnosticStderr(from: stderrText)

        guard status == 0 else {
            throw FastServiceError.processFailed(status: status, stderr: diagnosticStderrText)
        }

        #if DEBUG
        if !diagnosticStderrText.isEmpty {
            print("fast stderr: \(diagnosticStderrText)")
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

    private func diagnosticStderr(from text: String) -> String {
        text
            .split(whereSeparator: \.isNewline)
            .filter { !$0.hasPrefix("FAST_PROGRESS ") }
            .joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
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

    private let lineHandler: (@Sendable (String) -> Void)?
    private let lock = NSLock()
    private var data = Data()
    private var lineBuffer = Data()

    init(lineHandler: (@Sendable (String) -> Void)? = nil) {
        self.lineHandler = lineHandler
    }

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
        flushPendingLine()

        lock.lock()
        defer { lock.unlock() }
        return data
    }

    func cancel() {
        pipe.fileHandleForReading.readabilityHandler = nil
    }

    private func append(_ chunk: Data) {
        guard !chunk.isEmpty else { return }

        let lines: [String]
        lock.lock()
        data.append(chunk)
        lines = readLines(from: chunk)
        lock.unlock()

        lines.forEach { lineHandler?($0) }
    }

    private func readLines(from chunk: Data) -> [String] {
        guard lineHandler != nil else { return [] }

        var lines: [String] = []
        lineBuffer.append(chunk)
        while let newline = lineBuffer.firstIndex(of: 10) {
            let lineData = lineBuffer[..<newline]
            let next = lineBuffer.index(after: newline)
            lineBuffer.removeSubrange(lineBuffer.startIndex..<next)

            var line = String(decoding: lineData, as: UTF8.self)
            if line.last == "\r" {
                line.removeLast()
            }
            lines.append(line)
        }
        return lines
    }

    private func flushPendingLine() {
        guard lineHandler != nil else { return }

        let line: String?
        lock.lock()
        if lineBuffer.isEmpty {
            line = nil
        } else {
            line = String(decoding: lineBuffer, as: UTF8.self)
            lineBuffer.removeAll()
        }
        lock.unlock()

        if let line {
            lineHandler?(line)
        }
    }
}
