import Foundation
import SwiftUI

enum RestoreChoice: String, Identifiable {
    case original = "Restore Original Settings"
    case defaults = "Restore System Defaults"
    var id: String { rawValue }
}

final class SettingsViewModel: ObservableObject {
    @Published var advanced = false
    @Published var systemSettingsExpanded = false
    @Published var systemSettingsMessage: String?
    @Published var confirm: RestoreChoice?
    @Published var copied = false
    @Published private(set) var current: Preferences?
    @Published private(set) var original: Preferences?
    @Published private(set) var draft = Preferences.systemDefaults
    @Published private(set) var editedKeys: Set<PreferenceKey> = []
    @Published private(set) var busy = false
    @Published private(set) var message = "Reading current preferences…"
    @Published private(set) var failed = false
    @Published private(set) var details: [String] = []
    @Published private(set) var pendingLogoutQuit: Bool?
    let mock: Bool
    var presentLogoutConfirmation: (() -> Void)?
    var requestLogout: (() throws -> Void)?
    var quit: (() -> Void)?
    private let engine: PreferenceEngine
    private let queue = DispatchQueue(label: "NotchFit.preference-operation", qos: .userInitiated)

    init(engine: PreferenceEngine, mock: Bool) { self.engine = engine; self.mock = mock }

    var canApply: Bool { !busy && pendingLogoutQuit == nil && current != nil && original != nil }
    func load(completion: (() -> Void)? = nil) {
        guard !busy, pendingLogoutQuit == nil else { return }
        busy = true
        let engine = self.engine
        queue.async {
            let result = Result { try engine.load() }
            let log = engine.service.drainLog()
            DispatchQueue.main.async {
                self.details = log
                switch result {
                case .success(let values):
                    self.current = values.current
                    self.original = values.original
                    self.draft = values.current
                    self.editedKeys.removeAll()
                    self.failed = false
                    self.message = "Current preferences loaded."
                case .failure(let error):
                    self.current = nil
                    self.original = nil
                    self.editedKeys.removeAll()
                    self.failed = true
                    self.message = error.localizedDescription
                }
                self.busy = false
                completion?()
            }
        }
    }

    func usePreset(_ spacing: Int, _ padding: Int) {
        guard !busy else { return }
        stage(.integer(spacing), for: .spacing)
        stage(.integer(padding), for: .padding)
    }

    func apply(quitAfter: Bool = false, target: Preferences? = nil, completion: ((OperationResult) -> Void)? = nil) {
        guard canApply else { return }
        let keys = target == nil ? editedKeys : Set(PreferenceKey.allCases)
        let target = target ?? draft
        busy = true
        failed = false
        message = "Applying and verifying preferences…"
        let engine = self.engine
        queue.async {
            let result = engine.apply(target, keys: keys)
            DispatchQueue.main.async {
                self.current = result.current
                self.failed = !result.succeeded
                self.message = result.message
                self.details = result.details
                if let verified = result.current {
                    if result.succeeded {
                        self.draft = verified
                        self.editedKeys.removeAll()
                    } else {
                        // Keep intended edits on failure, but rebase untouched drafts to
                        // the latest read-back so a retry cannot overwrite unrelated changes.
                        for key in PreferenceKey.allCases where !self.editedKeys.contains(key) {
                            self.draft[key] = verified[key]
                        }
                    }
                }
                if result.succeeded && result.didChange {
                    self.pendingLogoutQuit = quitAfter
                }
                self.busy = false
                completion?(result)
                if result.succeeded && result.didChange {
                    if self.pendingLogoutQuit != nil { self.presentLogoutConfirmation?() }
                } else if result.succeeded && quitAfter {
                    self.quit?()
                }
            }
        }
    }

    // The preference transaction is already verified and complete. Choosing Later
    // never changes the session; choosing Log Out Now delegates to macOS.
    func resolveLogout(now: Bool) {
        guard let quitAfter = pendingLogoutQuit else { return }
        pendingLogoutQuit = nil
        guard now else {
            message = "Settings saved. Log out and back in later to apply the menu bar changes."
            if quitAfter { quit?() }
            return
        }
        do {
            guard let requestLogout else {
                throw PreferenceError(message: "Logout is unavailable.")
            }
            try requestLogout()
            message = mock
                ? "Mock logout requested. No real session changes."
                : "Logout requested. If you remain signed in, choose Log Out from the Apple menu."
            // Let macOS terminate the app as part of logout; if cancelled it remains open.
        } catch {
            failed = true
            message = "Settings saved, but logout could not be requested. Use Apple menu > Log Out. " + error.localizedDescription
        }
    }

    func sliderValue(_ key: PreferenceKey) -> Double {
        Double(min(24, max(0, draft[key].integer ?? (key == .spacing ? 12 : 8))))
    }

    func change(_ key: PreferenceKey, _ value: Double) {
        stage(.integer(Int(value.rounded())), for: key)
    }

    private func stage(_ value: PreferenceValue, for key: PreferenceKey) {
        guard canApply, let current else { return }
        draft[key] = value
        if value == current[key] { editedKeys.remove(key) }
        else { editedKeys.insert(key) }
    }

    func keepCurrent(_ key: PreferenceKey) {
        guard canApply, let current else { return }
        draft[key] = current[key]
        editedKeys.remove(key)
    }

    func stageSystemDefault(_ key: PreferenceKey) { stage(.missing, for: key) }

    var commands: String {
        guard !editedKeys.isEmpty else { return "# No changes requested. Both preferences will only be read." }
        return PreferenceKey.allCases.filter { editedKeys.contains($0) }.map { key in
            let base = "defaults -currentHost"
            switch draft[key] {
            case .missing: return "\(base) delete -globalDomain \(key.rawValue)"
            case .integer(let value): return "\(base) write -globalDomain \(key.rawValue) -int \(value)"
            }
        }.joined(separator: "\n")
    }
}
