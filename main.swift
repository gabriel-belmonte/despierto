import AppKit
import IOKit.pwr_mgt
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private var assertionID: IOPMAssertionID = 0
    private var active = false
    private var endDate: Date?
    private var timer: Timer?
    // Los dos iconos se dibujan una sola vez y se reutilizan.
    private lazy var awakeIcon = owlImage(awake: true, filled: true)
    private lazy var asleepIcon = owlImage(awake: false, filled: false)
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
        resumeAfterUpdate()
        startUpdateChecks()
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

        let update = item(updateInProgress ? "Checking for updates…" : "Check for updates…",
                          #selector(checkForUpdatesAction))
        update.isEnabled = !updateInProgress
        menu.addItem(update)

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

    /// Minutos redondeados hacia arriba, como una cuenta atrás: con 14:30 restantes
    /// muestra "15 min", y "1 min" durante el último minuto.
    private func format(_ seconds: TimeInterval) -> String {
        let total = Int((max(0, seconds) / 60).rounded(.up))
        let h = total / 60, m = total % 60
        return h > 0 ? "\(h) h \(m) min" : "\(m) min"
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
        start(until: minutes > 0 ? Date().addingTimeInterval(TimeInterval(minutes * 60)) : nil)
    }

    /// `until`: hasta cuándo; nil = indefinidamente.
    private func start(until end: Date?) {
        if !active {
            let result = IOPMAssertionCreateWithName(
                kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
                IOPMAssertionLevel(kIOPMAssertionLevelOn),
                "Despierto is keeping the screen awake" as CFString,
                &assertionID)
            guard result == kIOReturnSuccess else { return }
            active = true
        }
        endDate = end
        tick()
    }

    /// Actualiza la cuenta atrás y programa el siguiente aviso justo cuando cambie el
    /// minuto que se muestra (o cuando se acabe el tiempo). Sin cuenta atrás, ninguno.
    private func tick() {
        timer?.invalidate()
        timer = nil
        guard active, let end = endDate else { updateIcon(); return }
        let remaining = end.timeIntervalSinceNow
        if remaining <= 0 { stop(); return }
        updateIcon()
        // Los minutos cambian cuando lo que queda es múltiplo de 60 s; un poco después,
        // para que el redondeo ya dé el minuto siguiente.
        let delay = remaining.truncatingRemainder(dividingBy: 60) + 0.05
        let t = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            self?.tick()
        }
        // Margen para que macOS agrupe este aviso con otros y ahorre energía.
        t.tolerance = 3
        timer = t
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
        button.image = active ? awakeIcon : asleepIcon
        if active, let end = endDate {
            button.title = " " + format(end.timeIntervalSinceNow)
        } else {
            button.title = ""
        }
        button.toolTip = statusText() + "\nClick: turn on/off · Right-click: options"
    }

    func applicationWillTerminate(_ notification: Notification) { stop() }

    // MARK: - Estado tras actualizar

    private let resumeSavedAtKey = "resumeSavedAt"
    private let resumeEndDateKey = "resumeEndDate"

    /// Antes de reiniciar por una actualización: guarda si estaba activa y hasta cuándo.
    private func saveStateForResume() {
        let defaults = UserDefaults.standard
        guard active else { return }
        defaults.set(Date(), forKey: resumeSavedAtKey)
        defaults.set(endDate, forKey: resumeEndDateKey)  // nil = indefinidamente
    }

    /// Al abrirse: si se acaba de reiniciar por una actualización, vuelve a activarse
    /// con el tiempo que le quedaba. Un estado de hace más de 2 minutos se descarta
    /// (por ejemplo, si la actualización falló y la app se abre otro día).
    private func resumeAfterUpdate() {
        let defaults = UserDefaults.standard
        guard let savedAt = defaults.object(forKey: resumeSavedAtKey) as? Date else { return }
        let end = defaults.object(forKey: resumeEndDateKey) as? Date
        defaults.removeObject(forKey: resumeSavedAtKey)
        defaults.removeObject(forKey: resumeEndDateKey)
        guard abs(savedAt.timeIntervalSinceNow) < 120 else { return }
        if let end, end <= Date() { return }
        start(until: end)
    }

    // MARK: - Actualizaciones

    private var updateTimer: Timer?
    private var updateInProgress = false
    private let checkInterval: TimeInterval = 24 * 3600
    private var skippedVersion: String? {
        get { UserDefaults.standard.string(forKey: "skippedVersion") }
        set { UserDefaults.standard.set(newValue, forKey: "skippedVersion") }
    }
    private var lastUpdateCheck: Date? {
        get { UserDefaults.standard.object(forKey: "lastUpdateCheck") as? Date }
        set { UserDefaults.standard.set(newValue, forKey: "lastUpdateCheck") }
    }

    /// Comprueba poco después de abrirse, y después cada vez que hayan pasado 24 h desde
    /// la última comprobación: lo mira cada hora y al despertar el Mac, porque los
    /// temporizadores se paran mientras el Mac duerme.
    private func startUpdateChecks() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 10) { [weak self] in
            self?.checkForUpdates(manual: false)
        }
        let t = Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { [weak self] _ in
            self?.checkForUpdatesIfDue()
        }
        t.tolerance = 600
        updateTimer = t
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            // Los temporizadores se paran mientras el Mac duerme: pon al día la cuenta
            // atrás (o apágate si el tiempo ya pasó).
            self?.tick()
            // Un poco de espera para que la red vuelva tras despertar.
            DispatchQueue.main.asyncAfter(deadline: .now() + 30) { self?.checkForUpdatesIfDue() }
        }
    }

    private func checkForUpdatesIfDue() {
        if let last = lastUpdateCheck, Date().timeIntervalSince(last) < checkInterval { return }
        checkForUpdates(manual: false)
    }

    @objc private func checkForUpdatesAction() { checkForUpdates(manual: true) }

    /// `manual`: el usuario lo pidió desde el menú, así que también se le avisa si no hay
    /// nada nuevo o si falla. Las comprobaciones automáticas solo avisan si hay versión nueva.
    private func checkForUpdates(manual: Bool) {
        guard !updateInProgress else { return }
        updateInProgress = true
        Task { @MainActor in
            defer { updateInProgress = false }
            do {
                let latest = try await Updater.fetchLatest()
                lastUpdateCheck = Date()
                guard let release = latest,
                      Updater.isNewer(release.version, than: Updater.currentVersion)
                else {
                    if manual {
                        showAlert("Despierto is up to date",
                                  "You have the latest version (\(Updater.currentVersion)).")
                    }
                    return
                }
                if !manual && release.version == skippedVersion { return }
                await offer(release)
            } catch {
                if manual { showAlert("Couldn't check for updates", error.localizedDescription) }
            }
        }
    }

    @MainActor private func offer(_ release: Updater.Release) async {
        let alert = NSAlert()
        alert.messageText = "Despierto \(release.version) is available"
        var info = "You have version \(Updater.currentVersion)."
        if active { info += " Despierto will stay on after it restarts." }
        let notes = release.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        if !notes.isEmpty { info += "\n\n" + String(notes.prefix(600)) }
        alert.informativeText = info
        alert.addButton(withTitle: "Install and Restart")
        alert.addButton(withTitle: "Later")
        alert.addButton(withTitle: "Skip This Version")
        NSApp.activate(ignoringOtherApps: true)

        switch alert.runModal() {
        case .alertFirstButtonReturn:
            let target = Bundle.main.bundleURL
            do {
                let newApp = try await Updater.download(release, for: target)
                try Updater.install(newApp, replacing: target)
                saveStateForResume()
                stop()
                Updater.relaunch(target)
            } catch {
                showAlert("Couldn't install the update", error.localizedDescription)
            }
        case .alertThirdButtonReturn:
            skippedVersion = release.version
        default:
            break
        }
    }

    @MainActor private func showAlert(_ title: String, _ message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
