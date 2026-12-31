import Foundation

enum PreferenceKey: String, CaseIterable, Codable {
    case spacing = "NSStatusItemSpacing"
    case padding = "NSStatusItemSelectionPadding"
}

enum PreferenceValue: Equatable, Codable {
    case missing
    case integer(Int)

    var display: String {
        switch self { case .missing: return "System default"; case .integer(let value): return String(value) }
    }
    var integer: Int? {
        if case .integer(let value) = self { return value }
        return nil
    }
}

struct Preferences: Equatable, Codable {
    var spacing: PreferenceValue
    var padding: PreferenceValue

    subscript(_ key: PreferenceKey) -> PreferenceValue {
        get { key == .spacing ? spacing : padding }
        set { if key == .spacing { spacing = newValue } else { padding = newValue } }
    }

    static let systemDefaults = Preferences(spacing: .missing, padding: .missing)
    static func custom(_ spacing: Int, _ padding: Int) -> Self {
        .init(spacing: .integer(spacing), padding: .integer(padding))
    }
}

struct PreferenceError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

struct OperationResult {
    let succeeded: Bool
    let message: String
    let current: Preferences?
    let details: [String]
}
