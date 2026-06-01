import AppKit

@MainActor
final class StatusBarController: NSObject, NSMenuDelegate {

    private let statusItem: NSStatusItem
    private let menu = NSMenu()
    private var refreshTimer: Timer?
    private let refreshInterval: TimeInterval

    private var latest: Usage?
    private var lastError: String?
    private var lastUpdated: Date?
    private var isMenuOpen = false

    override init() {
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.refreshInterval = StatusBarController.readRefreshInterval()
        super.init()

        if let button = statusItem.button {
            button.attributedTitle = TitleFormatter.fallback()
            button.image = UsageIconRenderer.image(from: nil)
            button.imagePosition = .imageLeft
            button.toolTip = UsageIconRenderer.tooltip(from: nil)
        }

        menu.delegate = self
        menu.autoenablesItems = false
        statusItem.menu = menu
        rebuildMenu()

        Task { await self.refresh(manual: false) }

        let timer = Timer(timeInterval: refreshInterval, repeats: true) { [weak self] _ in
            Task { await self?.refresh(manual: false) }
        }
        RunLoop.main.add(timer, forMode: .common)
        refreshTimer = timer
    }

    deinit {
        refreshTimer?.invalidate()
    }

    private static func readRefreshInterval() -> TimeInterval {
        let raw = ProcessInfo.processInfo.environment["CLAUDE_USAGE_POLL_SECONDS"]
        guard let raw, let seconds = TimeInterval(raw), seconds >= 10 else {
            return 30
        }
        return seconds
    }

    private func refresh(manual: Bool) async {
        let result = manual
            ? await UsageAPI.shared.refreshUsage()
            : await UsageAPI.shared.fetchUsage()

        switch result {
        case .success(let usage):
            latest = usage
            lastError = usage.ok ? nil : (usage.error ?? "unknown error")
        case .failure(let error):
            lastError = error.localizedDescription
        }

        lastUpdated = Date()
        render()
    }

    private func render() {
        guard let button = statusItem.button else { return }

        if let latest, latest.ok {
            button.attributedTitle = TitleFormatter.title(from: latest)
        } else {
            button.attributedTitle = TitleFormatter.fallback()
        }
        button.image = UsageIconRenderer.image(from: latest)
        button.imagePosition = .imageLeft
        button.toolTip = UsageIconRenderer.tooltip(from: latest)

        if isMenuOpen {
            rebuildMenu()
        }
    }

    private func rebuildMenu() {
        menu.removeAllItems()

        menu.addItem(NSMenuItem(title: "Claude Usage", action: nil, keyEquivalent: ""))
        menu.addItem(NSMenuItem.separator())

        if let usage = latest, usage.ok {
            menu.addItem(valueItem("5-hour window", value: remaining(usage.session_left)))
            menu.addItem(valueItem("Resets", value: resetSummary(in: usage.session_reset_in, at: usage.session_reset_at)))
            menu.addItem(NSMenuItem.separator())

            menu.addItem(valueItem("Weekly window", value: remaining(usage.week_left)))
            if let reset = usage.week_reset_in, !reset.isEmpty {
                menu.addItem(valueItem("Resets", value: reset))
            }
            if let plan = usage.plan_type, !plan.isEmpty {
                menu.addItem(valueItem("Plan", value: plan))
            }
        } else {
            menu.addItem(NSMenuItem(title: "No usage data", action: nil, keyEquivalent: ""))
            if let lastError, !lastError.isEmpty {
                for line in wrap(lastError, width: 52) {
                    menu.addItem(disabledItem(line))
                }
            }
        }

        menu.addItem(NSMenuItem.separator())
        menu.addItem(valueItem("Data", value: formattedDataUpdatedAt(latest?.fetched_at)))
        if let source = latest?.source, !source.isEmpty {
            menu.addItem(disabledItem(source))
        }

        menu.addItem(NSMenuItem.separator())

        let refresh = NSMenuItem(title: "Refresh", action: #selector(onRefresh), keyEquivalent: "r")
        refresh.target = self
        refresh.isEnabled = true
        menu.addItem(refresh)

        let openClaude = NSMenuItem(title: "Open Claude Usage Page", action: #selector(onOpenClaudeUsage), keyEquivalent: "")
        openClaude.target = self
        openClaude.isEnabled = true
        menu.addItem(openClaude)

        let quit = NSMenuItem(title: "Quit", action: #selector(onQuit), keyEquivalent: "q")
        quit.target = self
        quit.isEnabled = true
        menu.addItem(quit)
    }

    private func valueItem(_ label: String, value: String) -> NSMenuItem {
        let item = NSMenuItem(title: "\(label): \(value)", action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }

    private func disabledItem(_ title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }

    private func remaining(_ percent: Int?) -> String {
        guard let percent else { return "--" }
        return "\(percent)% remaining"
    }

    private func resetSummary(in resetIn: String?, at resetAt: String?) -> String {
        if let formatted = formattedClock(resetAt) {
            return "\(formatted) (\(resetIn ?? "--"))"
        }
        return resetIn ?? "--"
    }

    private func formattedClock(_ raw: String?) -> String? {
        guard let raw, !raw.isEmpty else { return nil }

        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let date = iso.date(from: raw) ?? {
            let fallback = ISO8601DateFormatter()
            fallback.formatOptions = [.withInternetDateTime]
            return fallback.date(from: raw)
        }()

        guard let date else { return nil }
        let formatter = DateFormatter()
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    private func formattedDataUpdatedAt(_ fetchedAt: String?) -> String {
        if let fetchedAt, let date = isoDate(fetchedAt) {
            return relativeFormatter.localizedString(for: date, relativeTo: Date())
        }
        if let lastUpdated {
            return "checked \(relativeFormatter.localizedString(for: lastUpdated, relativeTo: Date()))"
        }
        return "not checked yet"
    }

    private func isoDate(_ raw: String) -> Date? {
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = iso.date(from: raw) { return date }

        let fallback = ISO8601DateFormatter()
        fallback.formatOptions = [.withInternetDateTime]
        return fallback.date(from: raw)
    }

    private var relativeFormatter: RelativeDateTimeFormatter {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter
    }

    private func wrap(_ text: String, width: Int) -> [String] {
        var lines: [String] = []
        var current = ""

        for word in text.split(separator: " ") {
            let next = current.isEmpty ? String(word) : "\(current) \(word)"
            if next.count > width, !current.isEmpty {
                lines.append(current)
                current = String(word)
            } else {
                current = next
            }
        }

        if !current.isEmpty {
            lines.append(current)
        }
        return lines
    }

    @objc private func onRefresh() {
        Task { await self.refresh(manual: true) }
    }

    @objc private func onOpenClaudeUsage() {
        if let url = URL(string: "https://claude.ai/settings/usage") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func onQuit() {
        NSApplication.shared.terminate(nil)
    }

    func menuWillOpen(_ menu: NSMenu) {
        isMenuOpen = true
        rebuildMenu()
    }

    func menuDidClose(_ menu: NSMenu) {
        isMenuOpen = false
    }
}
