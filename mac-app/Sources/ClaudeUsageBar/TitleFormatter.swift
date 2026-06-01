import AppKit

/// Builds the NSAttributedString we show as the status bar title.
///
/// Format: `Claude 72% | 2h | W68%` - compact, using remaining percentages.
/// The `Claude` prefix uses a slightly heavier weight so the shape of the item
/// reads as a group, but the whole thing still blends into the menu bar.
enum TitleFormatter {

    private static let font = NSFont.menuBarFont(ofSize: 0)
    private static let emphasisFont = NSFont.systemFont(
        ofSize: NSFont.menuBarFont(ofSize: 0).pointSize,
        weight: .medium
    )

    /// Placeholder shown when we have no data.
    static func fallback() -> NSAttributedString {
        compose(parts: [
            ("Claude", emphasisFont, nil),
            (" -- | -- | W--", font, nil)
        ])
    }

    static func title(from usage: Usage) -> NSAttributedString {
        guard usage.ok, let sessionLeft = usage.session_left else {
            return fallback()
        }
        let severity = UsageSeverity.from(usage.session_left)
        let tint = color(for: severity)
        let resetShort = shortenDuration(usage.session_reset_in ?? "--")
        let week = usage.week_left.map { "W\($0)%" } ?? "W--"
        let product = usage.product ?? "Claude"

        return compose(parts: [
            (product, emphasisFont, tint),
            (" \(sessionLeft)% | \(resetShort) | \(week)", font, tint)
        ])
    }

    // MARK: - helpers

    private static func compose(parts: [(String, NSFont, NSColor?)]) -> NSAttributedString {
        let out = NSMutableAttributedString()
        for (text, font, color) in parts {
            var attrs: [NSAttributedString.Key: Any] = [.font: font]
            if let color = color { attrs[.foregroundColor] = color }
            out.append(NSAttributedString(string: text, attributes: attrs))
        }
        return out
    }

    private static func color(for severity: UsageSeverity) -> NSColor? {
        switch severity {
        case .normal, .unknown: return nil    // system default — adapts to dark/light
        case .warning:          return .systemYellow
        case .critical:         return .systemRed
        }
    }

    /// "2h 10m" → "2h"  ·  "45 minutes" → "45m"  ·  "--" → "--"
    private static func shortenDuration(_ raw: String) -> String {
        let trimmed = raw.replacingOccurrences(of: "  ", with: " ")
                         .trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty || trimmed == "--" { return "--" }
        if let h = trimmed.range(of: #"(\d+)\s*h"#, options: .regularExpression) {
            return String(trimmed[h]).replacingOccurrences(of: " ", with: "")
        }
        if let m = trimmed.range(of: #"(\d+)\s*m"#, options: .regularExpression) {
            return String(trimmed[m]).replacingOccurrences(of: " ", with: "")
        }
        return trimmed
    }
}
