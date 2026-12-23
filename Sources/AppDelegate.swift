import AppKit

// MARK: - Uygulama

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let store = UserDefaults.standard
    var timer: Timer?
    var termSignal: DispatchSourceSignal?

    var awake = false          // uyku kapalı mı
    var screenOff = false      // iç ekran kapalı istensin mi
    var externalTicks = 0      // monitör üst üste kaç kontroldür var
    var aloneSince: Date?      // kapak kapalı + monitör yok, ne zamandır
    var darkened = false

    var weDisabled: Bool {     // iç ekranı biz mi kapattık (çökmeye karşı kalıcı)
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

        // Önceki çalışma yarıda kaldıysa uykuyu geri aç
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

    // Kurtarma: uygulama açıkken Spotlight'tan tekrar açılırsa her şeyi normale döndür
    func applicationShouldHandleReopen(_ a: NSApplication, hasVisibleWindows: Bool) -> Bool {
        stopAll()
        return false
    }

    func applicationWillTerminate(_ n: Notification) { stopAll() }

    // MARK: Mantık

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
            // Monitör en az iki kontroldür duruyorsa kapat
            if let id = online, externalTicks >= 2 {
                weDisabled = true
                if !setDisplay(id, enabled: false) { weDisabled = false }
            }
        } else if online != nil {
            weDisabled = false
        } else if weDisabled || !lid {
            // Kapak kapalıyken macOS'in kendi clamshell davranışıyla kavga etme: bir kez dene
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
            NSLog("Clamshell: pmset çalışmadı, kurulumu tekrar çalıştır")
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

    // MARK: Menü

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
        add(menu, awake || screenOff ? "Clamshell'i Durdur" : "Clamshell'i Başlat", #selector(toggleAll))
        if screenOff && !hasRealExternal() { add(menu, "Monitör bekleniyor, iç ekran açık", nil) }
        menu.addItem(.separator())
        add(menu, "İç ekranı kapat", #selector(toggleScreen), on: screenOff)
        add(menu, "Uykuyu engelle", #selector(toggleAwake), on: awake)
        menu.addItem(.separator())
        add(menu, "Çık", #selector(quit))
    }

    @objc func toggleAll() {
        if awake || screenOff { stopAll() } else { setAwake(true); setScreenOff(true) }
    }
    @objc func toggleScreen() { setScreenOff(!screenOff) }
    @objc func toggleAwake() { setAwake(!awake) }
    @objc func quit() { NSApp.terminate(nil) }
}
