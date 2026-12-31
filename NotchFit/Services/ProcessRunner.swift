import Foundation
import Darwin

struct CommandResult {
    let status: Int32
    let output: String
    let error: String
}

protocol CommandRunning {
    func run(_ arguments: [String]) throws -> CommandResult
}

// File-backed capture avoids pipe-buffer deadlocks. The child is reaped before returning.
struct ProcessRunner: CommandRunning {
    var timeout: TimeInterval = 5
    func run(_ arguments: [String]) throws -> CommandResult {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("NotchFit-" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: folder) }
        let out = folder.appendingPathComponent("out")
        let err = folder.appendingPathComponent("err")
        guard FileManager.default.createFile(atPath: out.path, contents: nil),
              FileManager.default.createFile(atPath: err.path, contents: nil) else {
            throw PreferenceError(message: "Unable to capture execution output.")
        }
        let stdout = try FileHandle(forWritingTo: out)
        defer { try? stdout.close() }
        let stderr = try FileHandle(forWritingTo: err)
        defer { try? stderr.close() }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/defaults")
        process.arguments = arguments
        var environment = ProcessInfo.processInfo.environment
        environment["LC_ALL"] = "C"
        environment["LANG"] = "C"
        process.environment = environment
        process.standardOutput = stdout
        process.standardError = stderr
        process.standardInput = FileHandle.nullDevice
        let done = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in done.signal() }
        try process.run()
        if done.wait(timeout: .now() + timeout) == .timedOut {
            if process.isRunning { process.terminate() }
            if done.wait(timeout: .now() + 1) == .timedOut {
                if process.isRunning { kill(process.processIdentifier, SIGKILL) }
                process.waitUntilExit()
            }
            throw PreferenceError(message: "The defaults command timed out.")
        }
        let output = String(decoding: try Data(contentsOf: out), as: UTF8.self)
        let error = String(decoding: try Data(contentsOf: err), as: UTF8.self)
        return CommandResult(status: process.terminationStatus, output: output, error: error)
    }
}

final class DefaultsPreferenceService: PreferenceService {
    private let runner: CommandRunning
    private var log: [String] = []
    init(runner: CommandRunning = ProcessRunner()) { self.runner = runner }

    private func execute(_ args: [String]) throws -> CommandResult {
        let full = ["-currentHost"] + args
        log.append("/usr/bin/defaults " + full.joined(separator: " "))
        do {
            let result = try runner.run(full)
            log.append("Exit \(result.status)" + (result.output.isEmpty ? "" : "\n" + result.output.trimmingCharacters(in: .whitespacesAndNewlines)) + (result.error.isEmpty ? "" : "\n" + result.error.trimmingCharacters(in: .whitespacesAndNewlines)))
            return result
        } catch {
            log.append(error.localizedDescription)
            throw error
        }
    }

    private func missing(_ result: CommandResult, key: PreferenceKey) -> Bool {
        let message = result.error.lowercased()
        return result.status == 1 && message.contains("does not exist") && message.contains(key.rawValue.lowercased())
    }

    private func checked(_ result: CommandResult, key: PreferenceKey) throws {
        guard result.status == 0 else {
            throw PreferenceError(message: "\(key.rawValue): \(result.error.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "defaults exited with status \(result.status)" : result.error.trimmingCharacters(in: .whitespacesAndNewlines))")
        }
    }

    func read(_ key: PreferenceKey) throws -> PreferenceValue {
        let type = try execute(["read-type", "-globalDomain", key.rawValue])
        if missing(type, key: key) { return .missing }
        try checked(type, key: key)
        guard type.output.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "type is integer" else {
            throw PreferenceError(message: "\(key.rawValue) has an unsupported preference type. No changes will be made.")
        }
        let result = try execute(["read", "-globalDomain", key.rawValue])
        if missing(result, key: key) { return .missing }
        try checked(result, key: key)
        guard let value = Int(result.output.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            throw PreferenceError(message: "\(key.rawValue) did not contain a valid integer.")
        }
        return .integer(value)
    }

    func set(_ value: PreferenceValue, for key: PreferenceKey) throws {
        switch value {
        case .missing:
            let result = try execute(["delete", "-globalDomain", key.rawValue])
            if missing(result, key: key) { return }
            try checked(result, key: key)
        case .integer(let integer):
            try checked(execute(["write", "-globalDomain", key.rawValue, "-int", String(integer)]), key: key)
        }
    }
    func drainLog() -> [String] { defer { log.removeAll() }; return log }
}
