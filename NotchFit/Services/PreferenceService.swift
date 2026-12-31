import Foundation

protocol PreferenceService: AnyObject {
    func read(_ key: PreferenceKey) throws -> PreferenceValue
    func set(_ value: PreferenceValue, for key: PreferenceKey) throws
    func drainLog() -> [String]
}

extension PreferenceService {
    func snapshot() throws -> Preferences {
        try Preferences(spacing: read(.spacing), padding: read(.padding))
    }
}

protocol BackupStore: AnyObject {
    func original() throws -> Preferences?
    func saveOriginal(_ value: Preferences) throws
}

final class FileBackupStore: BackupStore {
    private let url: URL
    init(url: URL) { self.url = url }
    func original() throws -> Preferences? {
        do { return try JSONDecoder().decode(Preferences.self, from: Data(contentsOf: url)) }
        catch let error as NSError where error.domain == NSCocoaErrorDomain && error.code == NSFileReadNoSuchFileError { return nil }
    }
    func saveOriginal(_ value: Preferences) throws {
        if try original() != nil { return }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(value).write(to: url, options: [.atomic])
    }
}

final class MemoryBackupStore: BackupStore {
    private var value: Preferences?
    func original() throws -> Preferences? { value }
    func saveOriginal(_ value: Preferences) throws { if self.value == nil { self.value = value } }
}

final class MockPreferenceService: PreferenceService {
    var values: Preferences
    var beforeRead: ((PreferenceKey) throws -> Void)?
    var beforeSet: ((PreferenceKey, PreferenceValue) throws -> Void)?
    private var log: [String] = []
    init(values: Preferences = .custom(12, 8)) { self.values = values }
    func read(_ key: PreferenceKey) throws -> PreferenceValue {
        try beforeRead?(key)
        log.append("Mock read \(key.rawValue): \(values[key].display)")
        return values[key]
    }
    func set(_ value: PreferenceValue, for key: PreferenceKey) throws {
        log.append("Mock set \(key.rawValue): \(value.display)")
        try beforeSet?(key, value)
        values[key] = value
    }
    func drainLog() -> [String] { defer { log.removeAll() }; return log }
}

// All calls are serialized by the view model. No preference writes occur at launch.
final class PreferenceEngine {
    let service: PreferenceService
    let backup: BackupStore
    init(service: PreferenceService, backup: BackupStore) { self.service = service; self.backup = backup }

    func load() throws -> (current: Preferences, original: Preferences) {
        let current = try service.snapshot()
        if let original = try backup.original() { return (current, original) }
        try backup.saveOriginal(current)
        return (current, current)
    }

    func apply(_ target: Preferences) -> OperationResult {
        var prior: Preferences?
        var attempted = false
        var notes: [String] = []
        do {
            let snapshot = try service.snapshot()
            prior = snapshot
            if try backup.original() == nil { try backup.saveOriginal(snapshot) }
            for key in PreferenceKey.allCases where snapshot[key] != target[key] {
                attempted = true
                try service.set(target[key], for: key)
            }
            let verified = try service.snapshot()
            guard verified == target else { throw PreferenceError(message: "Read-back verification did not match the requested settings.") }
            return .init(succeeded: true, message: "Both preferences verified.", current: verified, details: service.drainLog())
        } catch {
            let failure = error.localizedDescription
            if attempted, let prior {
                notes.append("Attempting rollback to pre-operation values.")
                for key in PreferenceKey.allCases {
                    do {
                        // Read may fail; still try restoring the known snapshot.
                        if (try? service.read(key)) != prior[key] { try service.set(prior[key], for: key) }
                    } catch { notes.append("Rollback \(key.rawValue): \(error.localizedDescription)") }
                }
                do {
                    let restored = try service.snapshot()
                    let ok = restored == prior
                    notes.append(ok ? "Rollback verified." : "Rollback verification failed.")
                    return .init(succeeded: false, message: failure + (ok ? "\nOriginal operation values restored." : "\nRollback incomplete. Review Advanced Details."), current: restored, details: service.drainLog() + notes)
                } catch {
                    notes.append("Rollback verification: \(error.localizedDescription)")
                    return .init(succeeded: false, message: failure + "\nRollback could not be verified. Review Advanced Details.", current: nil, details: service.drainLog() + notes)
                }
            }
            let current = try? service.snapshot()
            return .init(succeeded: false, message: failure + "\nNo preference write was attempted.", current: current, details: service.drainLog() + notes)
        }
    }
}
