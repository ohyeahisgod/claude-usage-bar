import AppKit

enum UsageIconRenderer {
    static let size = NSSize(width: 28, height: 24)

    static func image(from usage: Usage?) -> NSImage {
        let image = NSImage(size: size)
        image.lockFocus()
        drawBackground()

        let sessionLeft = usage?.session_left
        let weekLeft = usage?.week_left
        let sessionTint = color(for: sessionLeft)
        let weekTint = color(for: weekLeft)

        drawSessionRing(leftPercent: sessionLeft, resetText: shortResetText(usage?.session_reset_in), tint: sessionTint)
        drawWeeklyLine(leftPercent: weekLeft, tint: weekTint)

        image.unlockFocus()
        image.isTemplate = false
        return image
    }

    static func tooltip(from usage: Usage?) -> String {
        guard let usage = usage, usage.ok else {
            return "Claude usage unavailable"
        }
        let session = usage.session_left.map { "5h: \($0)% left" } ?? "5h: --"
        let reset = formattedResetAt(usage.session_reset_at).map { "resets \($0)" } ?? "reset \(usage.session_reset_in ?? "--")"
        let week = usage.week_left.map { "Week: \($0)% left" } ?? "Week: --"
        return "\(session), \(reset) · \(week)"
    }

    private static func drawBackground() {
        NSColor.clear.setFill()
        NSRect(origin: .zero, size: size).fill()
    }

    private static func drawSessionRing(leftPercent: Int?, resetText: String?, tint: NSColor) {
        let diameter: CGFloat = 15.5
        let lineWidth: CGFloat = 2.0
        let rect = NSRect(
            x: (size.width - diameter) / 2,
            y: 6.8,
            width: diameter,
            height: diameter
        )

        NSColor.labelColor.withAlphaComponent(0.28).setStroke()
        let base = NSBezierPath(ovalIn: rect)
        base.lineWidth = lineWidth
        base.stroke()

        guard let leftPercent = leftPercent else { return }

        let clamped = max(0, min(100, CGFloat(leftPercent)))
        let center = NSPoint(x: rect.midX, y: rect.midY)
        let radius = diameter / 2
        let path = NSBezierPath()
        path.appendArc(
            withCenter: center,
            radius: radius,
            startAngle: 90,
            endAngle: 90 - (360 * clamped / 100),
            clockwise: true
        )
        tint.setStroke()
        path.lineWidth = lineWidth
        path.lineCapStyle = .round
        path.stroke()

        if let resetText = resetText {
            drawCenteredResetText(resetText, in: rect)
        }
    }

    private static func drawWeeklyLine(leftPercent: Int?, tint: NSColor) {
        let width: CGFloat = 15.5
        let height: CGFloat = 2.0
        let rect = NSRect(
            x: (size.width - width) / 2,
            y: 1.7,
            width: width,
            height: height
        )

        NSColor.labelColor.withAlphaComponent(0.28).setFill()
        NSBezierPath(roundedRect: rect, xRadius: height / 2, yRadius: height / 2).fill()

        guard let leftPercent = leftPercent else { return }

        let clamped = max(0, min(100, CGFloat(leftPercent)))
        let fillRect = NSRect(
            x: rect.minX,
            y: rect.minY,
            width: max(height, rect.width * clamped / 100),
            height: rect.height
        )
        tint.setFill()
        NSBezierPath(roundedRect: fillRect, xRadius: height / 2, yRadius: height / 2).fill()
    }

    private static func color(for leftPercent: Int?) -> NSColor {
        guard let leftPercent = leftPercent else { return .labelColor }
        if leftPercent < 10 { return .systemRed }
        if leftPercent < 30 { return .systemYellow }
        return .labelColor
    }

    private static func shortResetText(_ raw: String?) -> String? {
        guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return nil
        }
        if let h = raw.range(of: #"(\d+)\s*h"#, options: .regularExpression) {
            let hours = String(raw[h]).replacingOccurrences(of: " ", with: "")
            if hours == "0h",
               let m = raw.range(of: #"(\d+)\s*m"#, options: .regularExpression) {
                return String(raw[m]).replacingOccurrences(of: " ", with: "")
            }
            return hours
        }
        if let m = raw.range(of: #"(\d+)\s*m"#, options: .regularExpression) {
            return String(raw[m]).replacingOccurrences(of: " ", with: "")
        }
        if raw == "now" { return "0m" }
        return nil
    }

    private static func drawCenteredResetText(_ text: String, in rect: NSRect) {
        let font = NSFont.monospacedDigitSystemFont(ofSize: text.count > 2 ? 5.8 : 6.8, weight: .semibold)
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center

        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.labelColor,
            .paragraphStyle: paragraph,
        ]
        let attributed = NSAttributedString(string: text, attributes: attrs)
        let textSize = attributed.size()
        let textRect = NSRect(
            x: rect.midX - textSize.width / 2,
            y: rect.midY - textSize.height / 2 - 0.1,
            width: textSize.width,
            height: textSize.height
        )
        attributed.draw(in: textRect)
    }

    private static func formattedResetAt(_ raw: String?) -> String? {
        guard let raw = raw, !raw.isEmpty else { return nil }

        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let date = iso.date(from: raw) ?? {
            let fallback = ISO8601DateFormatter()
            fallback.formatOptions = [.withInternetDateTime]
            return fallback.date(from: raw)
        }()

        guard let date = date else { return nil }
        let f = DateFormatter()
        f.dateFormat = "h:mm a"
        return f.string(from: date)
    }
}
