import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private let toggleItem = NSMenuItem(title: "", action: #selector(toggleSleep), keyEquivalent: "")
    private var timer: Timer?
    private var sleepBlocked: Bool?
    private var changing = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        toggleItem.target = self
        menu.addItem(toggleItem)
        menu.addItem(.separator())
        let quitItem = NSMenuItem(title: "Allow sleep and quit", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
        statusItem.menu = menu
        refresh()
        let timer = Timer(timeInterval: 5, repeats: true) { [weak self] _ in
            self?.refresh()
        }
        self.timer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func readSleepBlocked() -> Bool? {
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        process.arguments = ["-g"]
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            return nil
        }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0,
              let text = String(data: data, encoding: .utf8) else {
            return nil
        }
        for line in text.split(separator: "\n") {
            let fields = line.split(whereSeparator: { $0.isWhitespace })
            if fields.count == 2 && fields[0] == "SleepDisabled" {
                switch fields[1] {
                case "0": return false
                case "1": return true
                default: return nil
                }
            }
        }
        return nil
    }

    private func refresh() {
        sleepBlocked = readSleepBlocked()
        let title: String
        let symbol: String
        switch sleepBlocked {
        case true:
            title = "Sleep blocked"
            symbol = "cup.and.saucer.fill"
        case false:
            title = "Sleep allowed"
            symbol = "bed.double.fill"
        default:
            title = "Sleep unknown"
            symbol = "questionmark.circle"
        }
        statusItem.button?.title = ""
        statusItem.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)
        statusItem.button?.imagePosition = .imageOnly
        statusItem.button?.toolTip = title
        toggleItem.title = sleepBlocked == true ? "Allow sleep" : "Block sleep"
        toggleItem.isEnabled = sleepBlocked != nil && !changing
    }

    func menuWillOpen(_ menu: NSMenu) {
        refresh()
    }

    private func showError(_ message: String) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "Sleep Toggle"
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.runModal()
    }

    private func setSleepBlocked(_ blocked: Bool) -> Bool {
        changing = true
        toggleItem.isEnabled = false
        defer {
            changing = false
            refresh()
        }
        let value = blocked ? 1 : 0
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/sudo")
        process.arguments = ["-n", "/usr/bin/pmset", "-a", "disablesleep", String(value)]
        process.standardOutput = output
        process.standardError = output
        do {
            try process.run()
        } catch {
            showError(error.localizedDescription)
            return false
        }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            let detail = String(data: data, encoding: .utf8) ?? ""
            showError("Could not change the sleep setting. Check the one-time sudoers setup.\n\n" + detail)
            return false
        }
        guard readSleepBlocked() == blocked else {
            showError("Could not confirm the sleep setting. The app will stay open.")
            return false
        }
        return true
    }

    @objc private func toggleSleep() {
        refresh()
        guard !changing, let blocked = sleepBlocked else {
            return
        }
        _ = setSleepBlocked(!blocked)
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard !changing else {
            return .terminateCancel
        }
        if readSleepBlocked() == false {
            return .terminateNow
        }
        return setSleepBlocked(false) ? .terminateNow : .terminateCancel
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
