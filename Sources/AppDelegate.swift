import AppKit

// MARK: - App

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let store = UserDefaults.standard
    var timer: Timer?
    var termSignal: DispatchSourceSignal?

    var awake = false          // sleep is disabled
    var screenOff = false      // built-in display should be off
    var externalTicks = 0      // consecutive checks that saw a monitor
    var aloneSince: Date?      // lid closed with no monitor since
    var darkened = false

    var weDisabled: Bool {     // we turned the display off (persisted for crash recovery)
        get { store.bool(forKey: "weDisabled") }
        set { store.set(newValue, forKey: "weDisabled") }
    }
    var internalID: CGDirectDisplayID {
        let v = store.integer(forKey: "internalID")
        return v == 0 ? 1 : CGDirectDisplayID(v)
    }

    func applicationDidFinishLaunching(_ n: Notification) {
        signal(SIGTERM, SIG_IGN)
        let s = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        s.setEventHandler { NSApp.terminate(nil) }
        s.resume()
        termSignal = s

        // Re-enable sleep if the previous run did not exit cleanly
        if store.bool(forKey: "awakeSet"), setSleepDisabled(false) { store.set(false, forKey: "awakeSet") }

        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        item.menu = menu
        updateIcon()

        let t = Timer(timeInterval: 2, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        tick()
    }

    // Recovery: opening the app again while it is running restores everything
    func applicationShouldHandleReopen(_ a: NSApplication, hasVisibleWindows: Bool) -> Bool {
        stopAll()
        return false
    }

    func applicationWillTerminate(_ n: Notification) { stopAll() }

    // MARK: Logic

    func tick() {
        let lid = lidClosed()
        let external = hasRealExternal()
        externalTicks = external ? externalTicks + 1 : 0

        if let id = onlineInternal() { store.set(Int(id), forKey: "internalID") }

        syncInternal(lid: lid, external: external)

        guard awake else { aloneSince = nil; darkened = false; return }

        if lid && !external {
            let since = aloneSince ?? Date()
            aloneSince = since
            let alone = Date().timeIntervalSince(since)
            if !darkened && alone >= 4 {
                darkened = true
                run("/usr/bin/pmset", ["displaysleepnow"])
            }
            if alone > maxClosedAlone { stopAndSleep(lid: lid); return }
        } else {
            if darkened && external { wakeDisplays() }
            aloneSince = nil
            darkened = false
        }

        if batteryIsLow() { stopAndSleep(lid: lid) }
    }

    func syncInternal(lid: Bool, external: Bool) {
        let online = onlineInternal()
        if screenOff && external {
            // Only turn off once the monitor has been there for two checks
            if let id = online, externalTicks >= 2 {
                weDisabled = true
                if !setDisplay(id, enabled: false) { weDisabled = false }
            }
        } else if online != nil {
            weDisabled = false
        } else if weDisabled || !lid {
            // Lid closed: try once, do not fight macOS's own clamshell behavior
            if setDisplay(internalID, enabled: true) && lid { weDisabled = false }
        }
    }

    func setAwake(_ on: Bool) {
        guard on != awake else { return }
        if setSleepDisabled(on) {
            awake = on
            store.set(on, forKey: "awakeSet")
        } else {
            NSSound.beep()
            NSLog("Clamshell: pmset failed, run install.sh again")
        }
        updateIcon()
    }

    func setScreenOff(_ on: Bool) {
        screenOff = on
        syncInternal(lid: lidClosed(), external: hasRealExternal())
        updateIcon()
    }

    func stopAll() {
        setScreenOff(false)
        setAwake(false)
    }

    func stopAndSleep(lid: Bool) {
        stopAll()
        if lid { run("/usr/bin/pmset", ["sleepnow"]) }
    }

    // MARK: Menu

    func updateIcon() {
        let on = awake || screenOff
        item.button?.image = shellIcon(on: on)
            ?? NSImage(systemSymbolName: "laptopcomputer", accessibilityDescription: "Clamshell")
        item.button?.imagePosition = .imageOnly
        item.button?.imageScaling = .scaleNone
    }

    func add(_ menu: NSMenu, _ title: String, _ action: Selector?, on: Bool = false) {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: "")
        i.target = self
        i.state = on ? .on : .off
        i.isEnabled = action != nil
        menu.addItem(i)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let active = awake || screenOff
        let low = batteryIsLow()
        // Stopping always works; starting would be undone by the next check
        add(menu, active ? "Stop Clamshell" : "Start Clamshell", active || !low ? #selector(toggleAll) : nil)
        if low { add(menu, "Battery below \(lowBattery)%, plug in to start", nil) }
        if screenOff && !hasRealExternal() { add(menu, "Waiting for a monitor, built-in display stays on", nil) }
        menu.addItem(.separator())
        add(menu, "Turn off built-in display", #selector(toggleScreen), on: screenOff)
        add(menu, "Prevent sleep", awake || !low ? #selector(toggleAwake) : nil, on: awake)
        menu.addItem(.separator())
        add(menu, "Quit", #selector(quit))
    }

    @objc func toggleAll() {
        if awake || screenOff { stopAll() } else if !batteryIsLow() { setAwake(true); setScreenOff(true) }
    }
    @objc func toggleScreen() { setScreenOff(!screenOff) }
    @objc func toggleAwake() { if awake || !batteryIsLow() { setAwake(!awake) } }
    @objc func quit() { NSApp.terminate(nil) }
}
