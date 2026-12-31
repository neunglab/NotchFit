import Foundation
import SwiftUI

enum RestoreChoice: String, Identifiable {
    case original = "Restore Original Settings"
    case defaults = "Restore System Defaults"
    var id: String { rawValue }
}

final class SettingsViewModel: ObservableObject {
    @Published var advanced = false
    @Published var confirm: RestoreChoice?
    @Published var copied = false
    @Published private(set) var current: Preferences?
    @Published private(set) var original: Preferences?
    @Published var draft = Preferences.systemDefaults
    @Published private(set) var busy = false
    @Published private(set) var message = "Reading current preferences…"
    @Published private(set) var failed = false
    @Published private(set) var details: [String] = []
    let mock: Bool
    var quit: (() -> Void)?
    private let engine: PreferenceEngine
    private let queue = DispatchQueue(label: "NotchFit.preference-operation", qos: .userInitiated)

    init(engine: PreferenceEngine, mock: Bool) { self.engine = engine; self.mock = mock }

    var canApply: Bool { !busy && current != nil && original != nil }
    func load(completion: (() -> Void)? = nil) {
        guard !busy else { return }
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
                    self.failed = false
                    self.message = "Current preferences loaded."
                case .failure(let error):
                    self.current = nil
                    self.original = nil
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
        draft = .custom(spacing, padding)
    }

    func apply(quitAfter: Bool = false, target: Preferences? = nil, completion: ((OperationResult) -> Void)? = nil) {
        guard canApply else { return }
        let target = target ?? draft
        busy = true
        failed = false
        message = "Applying and verifying preferences…"
        let engine = self.engine
        queue.async {
            let result = engine.apply(target)
            DispatchQueue.main.async {
                self.current = result.current
                self.failed = !result.succeeded
                self.message = result.message
                self.details = result.details
                if result.succeeded { self.draft = target }
                self.busy = false
                completion?(result)
                if result.succeeded && quitAfter { self.quit?() }
            }
        }
    }

    func sliderValue(_ key: PreferenceKey) -> Double {
        Double(min(24, max(0, draft[key].integer ?? (key == .spacing ? 12 : 8))))
    }

    func change(_ key: PreferenceKey, _ value: Double) {
        guard !busy else { return }
        draft[key] = .integer(Int(value.rounded()))
    }

    var commands: String {
        PreferenceKey.allCases.map { key in
            let base = "defaults -currentHost"
            switch draft[key] {
            case .missing: return "\(base) delete -globalDomain \(key.rawValue)"
            case .integer(let value): return "\(base) write -globalDomain \(key.rawValue) -int \(value)"
            }
        }.joined(separator: "\n")
    }
}
