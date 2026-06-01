import Foundation

/// What the local API hands us.
struct Usage: Codable, Equatable {
    var ok: Bool
    var product: String?
    var session_used: Int?
    var session_left: Int?
    var session_reset_in: String?
    var session_reset_at: String?
    var week_used: Int?
    var week_left: Int?
    var week_reset_in: String?
    var week_reset_at: String?
    var primary_window_minutes: Int?
    var secondary_window_minutes: Int?
    var plan_type: String?
    var model: String?
    var fetched_at: String?
    var source: String?
    var error: String?
}

/// Severity tiers that drive the text colour in the menu bar.
///  - session_left >= 30  → normal (system colour, adapts to dark/light)
///  - session_left <  30  → warning (yellow)
///  - session_left <  10  → critical (red)
enum UsageSeverity {
    case unknown
    case normal
    case warning
    case critical

    static func from(_ sessionLeft: Int?) -> UsageSeverity {
        guard let left = sessionLeft else { return .unknown }
        if left < 10 { return .critical }
        if left < 30 { return .warning }
        return .normal
    }
}
