import AppKit

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
// Accessory = no Dock icon, no menu bar *menu* of its own — just a status item.
app.setActivationPolicy(.accessory)
app.run()
