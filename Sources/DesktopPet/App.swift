import AppKit
import ServiceManagement
import SwiftUI

// 🚀 entry point
@main
@MainActor
struct Main {
    static let delegate = AppDelegate()    // keep it alive

    static func main() {
        let app = NSApplication.shared
        app.delegate = delegate
        app.setActivationPolicy(.accessory) // no Dock icon
        app.run()
    }
}

// 🧩 wires everything together
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    var pets: [PetBrain] = []              // pets on screen (1 to all of them)
    var windows: [ObjectIdentifier: PetWindow] = [:]  // each pet's see-through window
    var gamesWindow: NSWindow?             // made on first Play
    let focus = Focus()                    // 🍅 focus/break cycle
    var nextMeet = Date()                  // 🤝 next pet meet-up allowed
    var nextJealous = Date()               // 😤 next jealousy allowed

    func applicationDidFinishLaunching(_ note: Notification) {
        // bring back whoever was out last time (default: hamster)
        let saved = (UserDefaults.standard.stringArray(forKey: "pets") ?? []).compactMap(Critter.init)
        for c in saved.isEmpty ? [.hamster] : saved { add(c) }
        focus.onChange = { [weak self] _ in self?.syncFocus() }

        // 🤝 check on the pets together every second
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.together() }
        }

        // 🕔 watch for work apps quitting
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(appQuit(_:)),
            name: NSWorkspace.didTerminateApplicationNotification, object: nil)
    }

    // 🔗 desktoppet://fail, desktoppet://pass, desktoppet://angry …
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls where url.scheme == "desktoppet" {
            switch url.host {
            case "login-on":  setLogin(true)                // 🚀 desktoppet://login-on
            case "login-off": setLogin(false)
            default:          pets.forEach { $0.react(url.host ?? "") }  // everyone reacts
            }
        }
    }

    // first place in line nobody has
    private func freeSlot() -> CGFloat {
        CGFloat((0...).first { n in !pets.contains { $0.slot == CGFloat(n) } }!)
    }

    // 🪟 put a pet on screen and start it
    private func add(_ c: Critter) {
        let pet = PetBrain(critter: c, slot: freeSlot())  // next ones line up to the left
        let w = PetWindow(brain: pet)
        w.onClick = { [weak self, weak pet] event, view in
            if let pet { self?.showMenu(event, in: view, for: pet) }
        }
        pet.friends = { [weak self, weak pet] in self?.pets.filter { $0 !== pet } ?? [] }
        pet.window = w
        pets.append(pet)
        windows[ObjectIdentifier(pet)] = w
        pet.start()                        // start the loop
        w.orderFrontRegardless()           // show it
        apply(focus.phase, to: pet)        // joins any focus/break going on
        save()
    }

    // MARK: - 🤝 pets together

    // the things they do when they meet (each step: animation, secs)
    private let meetUps: [[(String, Double)]] = [
        [("laugh", 6)],                    // 😆 laugh together
        [("cookie", 10)],                  // 🍪 snack together
        [("sleep", 14)],                   // 💤 nap side by side
        [("angry", 4), ("laugh", 5)],      // 😤 squabble… then laugh it off
        [("happy", 6)],                    // 🥰 happy sway
    ]

    private func together() {
        guard pets.count > 1 else { return }
        let now = Date()

        // 😤 pet one for a while → the one next to it gets jealous
        if now > nextJealous, let petted = pets.first(where: { $0.pettedFor > Config.jealousAfter }) {
            let near = pets.filter { $0 !== petted }.min {
                hypot($0.spot.x - petted.spot.x, $0.spot.y - petted.spot.y) < hypot($1.spot.x - petted.spot.x, $1.spot.y - petted.spot.y)
            }
            near?.react("angry", for: 3)
            nextJealous = now.addingTimeInterval(60)
        }

        // 🤝 two free ones (roaming / on break, same window) → meet up now and then
        guard now > nextMeet, let a = pets.filter(\.free).randomElement(),
              let b = pets.filter({ $0 !== a && $0.free && $0.windowID == a.windowID }).randomElement() else { return }
        nextMeet = now.addingTimeInterval(.random(in: Config.meetEvery))

        let (left, right) = a.spot.x <= b.spot.x ? (a, b) : (b, a)
        let mid = CGPoint(x: (a.spot.x + b.spot.x) / 2, y: (a.spot.y + b.spot.y) / 2)
        let gap = Config.petSize * SpriteSpecs.zoom * 0.45          // stand close, not overlapping
        let lp = CGPoint(x: mid.x - gap, y: mid.y), rp = CGPoint(x: mid.x + gap, y: mid.y)
        let far = max(hypot(lp.x - left.spot.x, lp.y - left.spot.y), hypot(rp.x - right.spot.x, rp.y - right.spot.y))
        let travel = Double(far / Config.meetSpeed)                 // both arrive together
        let steps = meetUps.randomElement()!

        left.meet(at: lp, faceLeft: false, travel: travel, steps: steps)   // faces right →
        right.meet(at: rp, faceLeft: true, travel: travel, steps: steps)   // ← faces left
    }

    // MARK: - 🍅 focus & breaks

    // show the current phase on every pet
    private func syncFocus() { pets.forEach { apply(focus.phase, to: $0) } }

    private func apply(_ phase: Focus.Phase, to pet: PetBrain) {
        switch phase {
        case .off:                 pet.badge = nil;                             pet.endBreak()
        case .focus(let e):        pet.badge = Badge(icon: "🍅", ends: e);      pet.endBreak()
        case .overtime(let s):     pet.badge = Badge(icon: "🔥", since: s);     pet.endBreak()  // in the zone
        case .rest(let e):         pet.badge = Badge(icon: "☕", ends: e);      pet.startBreak()
        }
    }

    @objc func startFocus(_ sender: NSMenuItem) { focus.startFocus(minutes: sender.tag) }
    @objc func takeBreak(_ sender: NSMenuItem)  { focus.startBreak(minutes: sender.tag) }
    @objc func breakNow(_ sender: NSMenuItem)   { focus.startBreak() }
    @objc func backToWork(_ sender: NSMenuItem) { focus.backToWork() }
    @objc func stopFocus(_ sender: NSMenuItem)  { focus.stop() }

    // 👋 take a pet off screen (it keeps its rest spot for next time)
    private func remove(_ pet: PetBrain) {
        pet.stop()
        windows.removeValue(forKey: ObjectIdentifier(pet))?.orderOut(nil)
        pets.removeAll { $0 === pet }
        save()
    }

    // 💾 remember who's out
    private func save() {
        for (n, p) in pets.enumerated() {
            p.speaks = n == 0              // 💬 one bubble is enough
            p.makeRoom()                   // 💺 seats for everyone
        }
        UserDefaults.standard.set(pets.map(\.critter.rawValue), forKey: "pets")
    }

    // menu actions carry the clicked pet in representedObject
    private func clicked(_ sender: NSMenuItem) -> PetBrain? { sender.representedObject as? PetBrain }

    // 🐾 bring a friend out too
    @objc func bringOther(_ sender: NSMenuItem) {
        guard let c = choice(sender) else { return }
        add(c)
    }

    // 🎉 bring everyone who's still home
    @objc func bringAll(_ sender: NSMenuItem) {
        for c in Critter.allCases where !pets.contains(where: { $0.critter == c }) { add(c) }
    }

    // 👋 send the clicked pet home (only when someone else stays out)
    @objc func sendHome(_ sender: NSMenuItem) {
        guard let pet = clicked(sender), pets.count > 1 else { return }
        remove(pet)
    }

    // 🚪 a work app quit → sad before 5pm on a work day, happy after
    @objc func appQuit(_ note: Notification) {
        let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        guard let id = app?.bundleIdentifier, Config.workApps.contains(id) else { return }
        let now = Calendar.current.dateComponents([.hour, .weekday], from: Date())
        guard let day = now.weekday, Config.workDays.contains(day) else { return }  // day off
        let mood = (now.hour ?? 0) < Config.workEndsAt ? "cry" : "happy"
        pets.forEach { $0.react(mood) }
    }

    // 📋 popup menu on click
    func showMenu(_ event: NSEvent, in view: NSView, for pet: PetBrain) {
        let menu = NSMenu()
        menu.addItem(item("🎮  Play", #selector(openGames(_:)), pet))

        // 🍅 focus / ☕ break, depending on what's going on
        switch focus.phase {
        case .off:
            menu.addItem(submenu("🍅  Focus", Config.focusMinutes, #selector(startFocus(_:)), pet))
            menu.addItem(submenu("☕  Take a break", Config.breakMinutes, #selector(takeBreak(_:)), pet))
        case .focus, .overtime:
            menu.addItem(item("☕  Break now", #selector(breakNow(_:)), pet))
            menu.addItem(item("⏹  Stop focus", #selector(stopFocus(_:)), pet))
        case .rest:
            menu.addItem(item("💼  Back to work", #selector(backToWork(_:)), pet))
            menu.addItem(item("⏹  Stop", #selector(stopFocus(_:)), pet))
        }
        menu.addItem(.separator())
        if pets.count < Critter.allCases.count {           // someone's still home
            menu.addItem(petMenu("🔄  Switch to", #selector(switchPet(_:)), pet))
            let bring = petMenu("🤝  Bring a friend", #selector(bringOther(_:)), pet)
            if pets.count < Critter.allCases.count - 1 {
                bring.submenu?.addItem(.separator())
                bring.submenu?.addItem(item("🎉  Everyone", #selector(bringAll(_:)), pet))
            }
            menu.addItem(bring)
        }
        if pets.count > 1 {
            menu.addItem(item("👋  Send \(pet.critter.emoji) \(pet.critter.name) home", #selector(sendHome(_:)), pet))
        }
        menu.addItem(.separator())
        if installed {                                    // 🚀 only for the /Applications copy
            let login = item("🚀  Open at login", #selector(toggleLogin(_:)), pet)
            login.state = SMAppService.mainApp.status == .enabled ? .on : .off
            menu.addItem(login)
        }
        menu.addItem(item("👋  Quit", #selector(quit), pet))
        let info = Bundle.main.infoDictionary
        let build = NSMenuItem(title: "v\(info?["CFBundleShortVersionString"] ?? "?") · build \(info?["CFBundleVersion"] ?? "?")",
                               action: nil, keyEquivalent: "")
        build.isEnabled = false                           // just a label
        menu.addItem(build)

        pet.menuOpen = true                // freeze the clicked pet
        NSMenu.popUpContextMenu(menu, with: event, for: view)  // blocks until closed
        pet.menuOpen = false
    }

    // small helper for menu rows
    private func item(_ title: String, _ action: Selector, _ pet: PetBrain) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: "")
        i.target = self
        i.representedObject = pet          // which pet was clicked
        return i
    }

    // "<title> ▸ 5 min / 10 min…" (minutes in each item's tag)
    private func submenu(_ title: String, _ minutes: [Int], _ action: Selector, _ pet: PetBrain) -> NSMenuItem {
        let parent = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let sub = NSMenu()
        for m in minutes {
            let i = item("\(m) min", action, pet)
            i.tag = m
            sub.addItem(i)
        }
        parent.submenu = sub
        return parent
    }

    // "<title> ▸ 🐰 Bunny / 🦊 Fox…" (everyone who isn't out yet; index in each item's tag)
    private func petMenu(_ title: String, _ action: Selector, _ pet: PetBrain) -> NSMenuItem {
        let parent = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let sub = NSMenu()
        for (n, c) in Critter.allCases.enumerated() where !pets.contains(where: { $0.critter == c }) {
            let i = item("\(c.emoji)  \(c.name)", action, pet)
            i.tag = n
            sub.addItem(i)
        }
        parent.submenu = sub
        return parent
    }

    // which critter was picked in a petMenu (nil if it's already out)
    private func choice(_ sender: NSMenuItem) -> Critter? {
        guard Critter.allCases.indices.contains(sender.tag) else { return nil }
        let c = Critter.allCases[sender.tag]
        return pets.contains { $0.critter == c } ? nil : c
    }

    // 🔄 become another critter
    @objc func switchPet(_ sender: NSMenuItem) {
        guard let pet = clicked(sender), let c = choice(sender) else { return }
        pet.critter = c
        save()
    }

    // 🎮 open (or re-show) games, themed for the pet you clicked
    @objc func openGames(_ sender: NSMenuItem) {
        guard let pet = clicked(sender) else { return }
        if gamesWindow == nil {
            let w = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 560, height: 560),
                styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
                backing: .buffered, defer: false)
            w.title = "Play"
            w.titlebarAppearsTransparent = true  // blend into theme
            w.isReleasedWhenClosed = false       // reuse it
            w.center()
            gamesWindow = w
        }
        gamesWindow?.contentView = NSHostingView(rootView: GamesView(brain: pet))
        NSApp.activate(ignoringOtherApps: true)  // bring to front
        gamesWindow?.makeKeyAndOrderFront(nil)
    }

    // 🚀 is this the installed copy?
    private var installed: Bool { Bundle.main.bundlePath.hasPrefix("/Applications/") }

    // 🚀 start with your Mac (macOS may ask you to approve it once)
    @objc func toggleLogin(_ sender: NSMenuItem) {
        setLogin(SMAppService.mainApp.status != .enabled)
    }

    private func setLogin(_ on: Bool) {
        guard installed else { return }                   // only the /Applications copy
        let app = SMAppService.mainApp
        do {
            if on { try app.register() } else { try app.unregister() }
        } catch {
            SMAppService.openSystemSettingsLoginItems()   // couldn't → let you do it there
        }
        if app.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
    }

    @objc func quit() {
        NSApp.terminate(nil)
    }
}
