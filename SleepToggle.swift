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

    /// Runs `sudo -n pmset -a disablesleep <value>`. Returns the exit status and output.
    private func runPmset(_ value: Int) -> (status: Int32, output: String)? {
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
            return nil
        }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus, String(data: data, encoding: .utf8) ?? "")
    }

    /// Asks once for an admin password and installs a sudoers rule that allows only
    /// the two pmset commands for the current user, without a password.
    private func installSudoersRule() -> Bool {
        NSApp.activate(ignoringOtherApps: true)
        let ask = NSAlert()
        ask.messageText = "Sleep Toggle needs a one-time setup"
        ask.informativeText = "Changing the sleep setting needs administrator rights. Sleep Toggle can add a rule that lets your user run only these two commands without a password:\n\npmset -a disablesleep 0\npmset -a disablesleep 1\n\nThe rule is saved in /etc/sudoers.d/sleep-toggle."
        ask.addButton(withTitle: "Set Up")
        ask.addButton(withTitle: "Cancel")
        guard ask.runModal() == .alertFirstButtonReturn else {
            return false
        }
        let user = NSUserName()
        guard !user.isEmpty, user.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || "._-".contains($0)) }) else {
            showError("Your user name has characters that the setup does not support. Use the manual setup in the README.")
            return false
        }
        let rule = "\(user) ALL=(root) NOPASSWD: /usr/bin/pmset -a disablesleep 0, /usr/bin/pmset -a disablesleep 1\n"
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent("sleep-toggle-\(UUID().uuidString).sudoers")
        do {
            try rule.write(to: temp, atomically: true, encoding: .utf8)
        } catch {
            showError(error.localizedDescription)
            return false
        }
        defer { try? FileManager.default.removeItem(at: temp) }
        let command = "/usr/sbin/visudo -cf '\(temp.path)' && /usr/bin/install -m 0440 -o root -g wheel '\(temp.path)' /private/etc/sudoers.d/sleep-toggle"
        var error: NSDictionary?
        NSAppleScript(source: "do shell script \"\(command)\" with administrator privileges")?.executeAndReturnError(&error)
        if let error = error {
            // -128 means the user cancelled the password dialog.
            if (error[NSAppleScript.errorNumber] as? Int) != -128 {
                showError("Setup failed.\n\n" + (error[NSAppleScript.errorMessage] as? String ?? ""))
            }
            return false
        }
        return true
    }

    private func setSleepBlocked(_ blocked: Bool) -> Bool {
        changing = true
        toggleItem.isEnabled = false
        defer {
            changing = false
            refresh()
        }
        let value = blocked ? 1 : 0
        guard var result = runPmset(value) else {
            return false
        }
        if result.status != 0 && result.output.contains("password") {
            guard installSudoersRule(), let retry = runPmset(value) else {
                return false
            }
            result = retry
        }
        guard result.status == 0 else {
            showError("Could not change the sleep setting.\n\n" + result.output)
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
