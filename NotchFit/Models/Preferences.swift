import Foundation

enum PreferenceKey: String, CaseIterable, Codable, Hashable {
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
    var didChange = false
}

// Preview-only model. These undocumented preference keys do not have a published
// pixel/point mapping; use an explicit, monotonic approximation, not a claimed measurement.
struct MenuBarPreviewValues: Equatable {
    let spacing: CGFloat
    let selectionPadding: CGFloat
    let usesEstimatedDefault: Bool
    let cappedForPreview: Bool

    init(_ preferences: Preferences) {
        let rawSpacing = preferences.spacing.integer ?? 12
        let rawPadding = preferences.padding.integer ?? 8
        // Bound only the rendering, never the saved value or command.
        spacing = CGFloat(min(48, max(0, rawSpacing)))
        selectionPadding = CGFloat(min(48, max(0, rawPadding)))
        usesEstimatedDefault = preferences.spacing.integer == nil || preferences.padding.integer == nil
        cappedForPreview = rawSpacing < 0 || rawSpacing > 48 || rawPadding < 0 || rawPadding > 48
    }

    // Use a direct spacing contribution plus room for the selection highlight.
    // Both controls change the preview independently without resizing glyphs.
    var effectiveGap: CGFloat { spacing + selectionPadding }
}
