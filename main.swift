import AppKit
import IOKit.pwr_mgt
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private var assertionID: IOPMAssertionID = 0
    private var active = false
    private var endDate: Date?
    private var timer: Timer?
    private var defaultMinutes: Int {
        get { UserDefaults.standard.object(forKey: "defaultMinutes") as? Int ?? 0 }
        set { UserDefaults.standard.set(newValue, forKey: "defaultMinutes") }
    }

    private let durations: [(String, Int)] = [
        ("15 minutes", 15), ("30 minutes", 30), ("1 hour", 60),
        ("2 hours", 120), ("5 hours", 300), ("Indefinitely", 0),
    ]

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.target = self
            button.action = #selector(statusClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        updateIcon()
    }

    // Clic izquierdo: activar/desactivar. Clic derecho (o ⌥/⌃ clic): menú.
    @objc private func statusClicked(_ sender: NSStatusBarButton) {
        let event = NSApp.currentEvent
        let wantsMenu = event?.type == .rightMouseUp
            || event?.modifierFlags.contains(.control) == true
            || event?.modifierFlags.contains(.option) == true
        if wantsMenu {
            statusItem.menu = buildMenu()
            statusItem.button?.performClick(nil)
            statusItem.menu = nil
        } else {
            active ? stop() : start(minutes: defaultMinutes)
        }
    }

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()
        menu.delegate = self

        let status = NSMenuItem(title: statusText(), action: nil, keyEquivalent: "")
        status.isEnabled = false
        menu.addItem(status)
        menu.addItem(.separator())

        if active {
            menu.addItem(item("Turn off", #selector(stopAction)))
            menu.addItem(.separator())
        }

        let header = NSMenuItem(title: "Keep awake for…", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        for (title, minutes) in durations {
            let it = item("   " + title, #selector(startAction(_:)))
            it.tag = minutes
            menu.addItem(it)
        }

        menu.addItem(.separator())
        let defaultsMenu = NSMenu()
        for (title, minutes) in durations {
            let it = item(title, #selector(setDefault(_:)))
            it.tag = minutes
            it.state = minutes == defaultMinutes ? .on : .off
            defaultsMenu.addItem(it)
        }
        let defaultsItem = NSMenuItem(title: "Click duration", action: nil, keyEquivalent: "")
        defaultsItem.submenu = defaultsMenu
        menu.addItem(defaultsItem)

        let login = item("Open at login", #selector(toggleLogin))
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)

        menu.addItem(.separator())
        menu.addItem(item("Quit", #selector(quit), key: "q"))
        return menu
    }

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let it = NSMenuItem(title: title, action: action, keyEquivalent: key)
        it.target = self
        return it
    }

    private func statusText() -> String {
        guard active else { return "Off: the screen can sleep" }
        guard let end = endDate else { return "On indefinitely" }
        return "On · \(format(end.timeIntervalSinceNow)) left"
    }

    private func format(_ seconds: TimeInterval) -> String {
        let s = max(0, Int(seconds))
        let h = s / 3600, m = (s % 3600) / 60
        if h > 0 { return "\(h) h \(m) min" }
        return m > 0 ? "\(m) min" : "\(s) s"
    }

    // MARK: - Acciones

    @objc private func startAction(_ sender: NSMenuItem) { start(minutes: sender.tag) }
    @objc private func stopAction() { stop() }
    @objc private func setDefault(_ sender: NSMenuItem) { defaultMinutes = sender.tag }
    @objc private func quit() { stop(); NSApp.terminate(nil) }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = "Couldn't change the login setting"
            alert.informativeText = "Move the app to the Applications folder and try again.\n\n\(error.localizedDescription)"
            alert.runModal()
        }
    }

    // MARK: - Mantener despierto

    private func start(minutes: Int) {
        if !active {
            let result = IOPMAssertionCreateWithName(
                kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
                IOPMAssertionLevel(kIOPMAssertionLevelOn),
                "Despierto is keeping the screen awake" as CFString,
                &assertionID)
            guard result == kIOReturnSuccess else { return }
            active = true
        }
        timer?.invalidate()
        endDate = minutes > 0 ? Date().addingTimeInterval(TimeInterval(minutes * 60)) : nil
        timer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            self?.tick()
        }
        updateIcon()
    }

    private func tick() {
        if let end = endDate, end <= Date() { stop() } else { updateIcon() }
    }

    private func stop() {
        if active { IOPMAssertionRelease(assertionID) }
        active = false
        endDate = nil
        timer?.invalidate()
        timer = nil
        updateIcon()
    }

    private func updateIcon() {
        guard let button = statusItem?.button else { return }
        button.image = owlImage(awake: active, filled: active)
        if active, let end = endDate {
            button.title = " " + format(end.timeIntervalSinceNow)
        } else {
            button.title = ""
        }
        button.toolTip = statusText() + "\nClick: turn on/off · Right-click: options"
    }

    func applicationWillTerminate(_ notification: Notification) { stop() }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
