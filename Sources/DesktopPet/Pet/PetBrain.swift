import AppKit
import QuartzCore

// 🐾 which buddy is out
enum Critter: String, CaseIterable {
    case hamster, octopus, bunny, fox, panda, penguin

    var emoji: String {
        switch self {
        case .hamster: "🐹"
        case .octopus: "🐙"
        case .bunny:   "🐰"
        case .fox:     "🦊"
        case .panda:   "🐼"
        case .penguin: "🐧"
        }
    }
    var name: String { rawValue.capitalized }
}

// 😶 big-picture mood
enum Mood {
    case working    // you're busy → it works with you
    case roaming    // you're away (or on a break) → it plays around
    case greeting   // you just came back
}

// 🤸 things it does while roaming
enum Trick {
    case none
    case walk       // wavy stroll somewhere
    case loop       // walk a little circle
    case hop        // 3 hops across
    case flip       // flips across
    case jump       // big leap, dizzy landing
    case nap        // little sleep
    case mug        // hide in a mug and peek out
    case peek       // hide half off-screen
    case special    // octopus: bubbles · penguin: belly slide · others: zoomies
    case social     // meeting up with the other pet
}

// 💻 work-mode activities
enum Chore { case work, snack, cookie, sip }

// 🧠 decides what one pet does
@MainActor
final class PetBrain: ObservableObject {
    // SwiftUI redraws when these change
    @Published var critter: Critter {
        didSet { sprites = SpriteLibrary(critter) }  // load its frames
    }
    @Published var bubble: String?
    @Published private(set) var mood: Mood = .working
    @Published var badge: Badge?                    // 🍅/☕ timer over its head (set by the app)
    @Published var speaks = true                    // only one pet shows speech bubbles (set by the app)
    var friends: () -> [PetBrain] = { [] }          // the other pets on screen (set by the app)
    private(set) var onBreak = false                // break → roams even if you're active

    // read by the view every frame
    private(set) var sprites: SpriteLibrary
    private(set) var facingLeft = false
    private(set) var dragging = false               // being carried by you
    var menuOpen = false                            // freeze while menu is up
    weak var window: NSWindow?

    // 🎞️ current animation
    private var anim = "idle"
    private var animStart: Double = 0
    private var animRate: Double = 1                // >1 = faster
    private var animPaused = false                  // hold first frame
    private var animPick: Int?                      // force one frame

    // 🕹️ state
    private var pos = CGPoint.zero                  // window bottom-left
    private var timer: Timer?
    private var last: Double = 0                    // last tick time
    private var moodStart: Double = 0
    private var moving = false
    private var typing = false
    private var homeTrip: CGFloat = 60              // speed for this trip home (pts/sec)

    // 🤸 current trick
    private var trick: Trick = .none
    private var trickStart: Double = 0
    private var trickEnd: Double = 0                // 0 = not set yet
    private var target = CGPoint.zero               // where it's heading
    private var walkAnim = "stroll"                 // walk or stroll
    private var peekSide: CGFloat = 0               // -1 left, 1 right

    // 🌊 wavy walk
    private var pathStart = CGPoint.zero
    private var pathDone: CGFloat = 0               // pts along the straight line
    private var waves: CGFloat = 1                  // S-bends on the way
    private var waveAmp: CGFloat = 0                // how far it sways sideways
    // 🔄 little loop
    private var loopCenter = CGPoint.zero
    private var loopRadius: CGFloat = 50
    private var loopAngle: Double = 0
    private var loopStartAngle: Double = 0
    private var loopDir: Double = 1                 // 1 counter-clockwise, -1 clockwise
    // 🦘 travel while airborne
    private var leap = CGVector.zero
    // 🪟 standing on a window (or not)
    private enum Stand { case onTop, crouch(until: Double), leap(from: CGPoint, start: Double) }
    private var stand: Stand = .onTop
    private var ledge: Ledges.Ledge?                // what it's on or jumping to: a window, or the screen's bottom
    private var seat: CGFloat = 0                   // its spot, measured from the window's left edge
    private var wanted: Ledges.Ledge?               // best place to be right now
    private var wantedSince: Double = 0
    private var lastScan: Double = 0
    private var followUntil: Double = 0             // window is moving → check it every frame
    private var strolling = false                   // little walk along the top
    private var nextStroll: Double = 0
    private var reseat = false                      // window was resized → find a new seat after
    private var leapTime: Double = 1
    private var leapHeight: CGFloat = 80
    // 🤝 meet-up with the other pet
    private var meetSteps: [(anim: String, secs: Double)] = []
    private var meetStep = 0
    private var meetStepEnd: Double = 0
    private var meetArrived = false
    private var meetFaceLeft = false
    private var meetSpeed: CGFloat = 60

    // 😤 reactions (VS Code, quitting work early…)
    private var reaction: String?                   // anim to play
    private var reactUntil: Double = 0
    private var fails: [Double] = []                // times of recent fails

    // 🤖 Claude Code (via hooks)
    enum ClaudeState { case idle, working, needsYou }
    @Published private(set) var claude: ClaudeState = .idle
    private var claudeSince: Double = 0

    // 💻 work-mode breaks
    private var chore: Chore = .work
    private var choreUntil: Double = 0
    private var nextSnack: Double = 0

    // 🥰 petting
    private var petted = false
    private var petStart: Double = 0                // when the hover began
    private var petAmount: Double = 0               // eases 0 → 1
    private var lastMouseX: CGFloat = 0
    private var lastDir: CGFloat = 0
    private var rubs: [Double] = []                 // times of back-and-forth
    private var laughUntil: Double = 0

    // 🐾 each critter keeps its own rest spot ("hamster.homeX", "octopus.homeX"…)
    let slot: CGFloat                               // 0 = first pet, 1 = second… (default spot shifts left)
    private func key(_ k: String) -> String { "\(critter.rawValue).\(k)" }

    init(critter c: Critter, slot: CGFloat = 0) {
        self.slot = slot
        critter = c
        sprites = SpriteLibrary(c)
    }

    // MARK: - start / stop

    // ▶️ kick off the 60fps loop
    func start() {
        pos = home
        if Config.sitOnWindows, let s = NSScreen.main {  // start at the bottom; hops up if there's a window
            let l = Ledges.floor(s)
            ledge = l
            pos.y = standY(l)
            seat = freeSeat(l) - l.minX
            pos = seatSpot(l)
            nextStroll = now + .random(in: 3...8)
        }
        window?.setFrameOrigin(pos)
        last = now
        moodStart = last
        nextSnack = last + Config.firstSnackAfter
        let t = Timer(timeInterval: 1 / Config.fps, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(t, forMode: .common)       // keeps running during menus
        timer = t
    }

    // 🛑 stop the loop (pet sent home)
    func stop() {
        timer?.invalidate()
        timer = nil
    }

    // MARK: - things the app tells it

    // 🖐️ you're carrying it
    func dragTo(_ origin: CGPoint) {
        if !dragging { dragging = true; moving = false }
        pos = origin
        window?.setFrameOrigin(origin)
    }

    // 📍 dropped → this is the new rest spot
    func drop() {
        dragging = false
        savedHome = pos
        if Config.sitOnWindows, let l = wanted ?? ledge {
            jumpTo(l, now)                          // hops onto the edge right below/above
        } else {
            pos = home                              // (clamped to screen)
        }
        setMood(onBreak ? .roaming : .working, now)  // on break → keep playing
    }

    // ☕ break: roam around (you being active won't stop it)
    func startBreak() {
        guard !onBreak else { return }
        onBreak = true
        setMood(.roaming, now)
    }

    // 💼 break over → happy wiggle, then back to its spot
    func endBreak() {
        guard onBreak else { return }
        onBreak = false
        setMood(.working, now)
        react("happy")
    }

    // 😤😭😆 something happened (desktoppet://<kind>)
    // fail → angry (3 within failWindow → cry) · pass → laugh if it was failing
    // angry / cry / laugh / happy → play that directly
    func react(_ kind: String, for secs: Double = Config.reactFor) {
        let t = now
        fails.removeAll { t - $0 > Config.failWindow }
        var a: String?
        switch kind {
        case "fail":
            fails.append(t)
            a = fails.count >= 3 ? "cry" : "angry"
        case "pass":
            if !fails.isEmpty { a = "laugh" }       // relief!
            fails.removeAll()
        case "claude-start":                        // 🤖 you sent claude a message
            setClaude(.working, t)
        case "claude-ask":                          // 🤖 claude needs your ok / input
            setClaude(.needsYou, t)
        case "claude-done":                         // 🤖 claude finished → celebrate
            setClaude(.idle, t)
            a = "happy"
        case "angry", "cry", "laugh", "happy":
            a = kind
        default:
            break
        }
        guard let a, sprites.has(a) else { return }
        reaction = a
        reactUntil = t + secs
        moving = false                              // stop and react
    }

    // 🤝 for the app's pet-to-pet logic
    var spot: CGPoint { pos }
    var windowID: Int? { onTop ? ledge?.id : nil }  // which window it's sitting on
    var free: Bool { mood == .roaming && !dragging && reaction == nil && trick != .social && settled }
    var pettedFor: Double { petted && !dragging ? now - petStart : 0 }

    // 🤝 walk to `p` in `travel` secs, face the other pet, then play the steps
    func meet(at p: CGPoint, faceLeft: Bool, travel: Double, steps: [(String, Double)]) {
        guard free, !steps.isEmpty else { return }
        moving = false
        trick = .social
        trickStart = now
        var p = p
        if onTop, let l = ledge { p = CGPoint(x: min(max(p.x, lane(l).lowerBound), lane(l).upperBound), y: standY(l)) }
        target = p
        meetSpeed = max(hypot(p.x - pos.x, p.y - pos.y) / CGFloat(max(travel, 0.5)), 15)
        meetSteps = steps.map { (anim: $0.0, secs: $0.1) }
        meetStep = 0
        meetArrived = false
        meetFaceLeft = faceLeft
    }

    private func setClaude(_ c: ClaudeState, _ t: Double) {
        claude = c
        claudeSince = t
    }

    // 👀 you're in claude's app and touched the mouse/keyboard since it asked
    private func sawClaude(_ t: Double) -> Bool {
        let age = t - claudeSince
        guard claude == .needsYou, age > Config.claudeAskMin, idle(Self.anyInput) < age,
              let app = NSWorkspace.shared.frontmostApplication?.bundleIdentifier else { return false }
        return Config.claudeApps.contains(app)
    }

    // MARK: - helpers

    private var now: Double { CACurrentMediaTime() }
    private var screen: CGRect { NSScreen.main?.visibleFrame ?? .zero }

    // ⌨️🖱️ secs since last input (no permissions needed)
    private static let anyInput = CGEventType(rawValue: ~0)!
    private func idle(_ type: CGEventType) -> Double {
        CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: type)
    }

    // 🏠 rest spot: where you last dropped it (default bottom-right)
    private var savedHome: CGPoint? {
        get {
            let d = UserDefaults.standard
            guard d.object(forKey: key("homeX")) != nil else { return nil }
            return CGPoint(x: d.double(forKey: key("homeX")), y: d.double(forKey: key("homeY")))
        }
        set {
            UserDefaults.standard.set(newValue?.x, forKey: key("homeX"))
            UserDefaults.standard.set(newValue?.y, forKey: key("homeY"))
        }
    }

    private var home: CGPoint {
        let s = screen
        let gap = Config.petSize * SpriteSpecs.zoom * slot  // others line up to the left
        let p = savedHome ?? CGPoint(x: maxX - gap, y: s.minY)
        return CGPoint(                             // keep the pet on screen
            x: min(max(p.x, minX), maxX),
            y: min(max(p.y, s.minY), s.maxY - Config.windowH))
    }

    // ↔️ window is wider than the pet → its empty sides may hang off-screen
    private var slack: CGFloat { (Config.windowW - Config.petSize * SpriteSpecs.zoom) / 2 }
    private var minX: CGFloat { screen.minX - slack }                    // pet touches left edge
    private var maxX: CGFloat { screen.maxX - Config.windowW + slack }   // pet touches right edge

    // pet's body area on screen (for hover/click)
    private var petRect: CGRect {
        let size = Config.petSize * SpriteSpecs.zoom
        let x = pos.x + (Config.windowW - size) / 2
        return CGRect(x: x, y: pos.y, width: size, height: size).insetBy(dx: size * 0.13, dy: size * 0.13)
    }

    private func randomSpot() -> CGPoint {
        if onTop, let l = ledge { return CGPoint(x: .random(in: lane(l)), y: standY(l)) }
        let s = screen
        return CGPoint(x: .random(in: minX...maxX), y: .random(in: s.minY...(s.maxY - Config.windowH)))
    }

    // keep the pet on screen; tells which edge it hit
    @discardableResult
    private func clampToScreen() -> (x: Bool, y: Bool) {
        if onTop, let l = ledge {                   // on a window → stay on its edge
            let r = lane(l)
            let cx = min(max(pos.x, r.lowerBound), r.upperBound)
            defer { pos = CGPoint(x: cx, y: standY(l)) }
            return (cx != pos.x, false)
        }
        let s = screen
        let cx = min(max(pos.x, minX), maxX), cy = min(max(pos.y, s.minY), s.maxY - Config.windowH)
        defer { pos = CGPoint(x: cx, y: cy) }
        return (cx != pos.x, cy != pos.y)
    }

    // MARK: - main loop

    private func tick() {
        let t = now
        let dt = min(t - last, 0.1)                 // cap big jumps
        last = t
        trackMouse(t, dt)
        lift += ((dragging ? Config.dragGrow : 1) - lift) * min(1, CGFloat(dt) * 12)  // 🖐️ grow while held
        if sawClaude(t) { setClaude(.idle, t) }     // you went to claude → bubble away
        if menuOpen { return }
        if dragging { pickAnim(t); return }         // you're carrying it
        let busy = updateStand(t, dt)               // 🪟 jumping onto / falling off a window
        if busy || t < reactUntil {                 // …or reacting to something
            pickAnim(t)
            if window?.frame.origin != pos { window?.setFrameOrigin(pos) }
            return
        }
        reaction = nil
        if claude != .idle && t - claudeSince > Config.claudeForgetAfter { setClaude(.idle, t) }  // hook missed

        let anyIdle = idle(Self.anyInput)
        let keyIdle = idle(.keyDown)

        switch mood {
        case .working:
            typing = keyIdle < Config.typingCountsFor
            if canStroll && t > nextStroll { startStroll(t) }
            if strolling && petted {                   // 🥰 stop to be petted
                moving = false
            } else if walk(toward: restSpot, dt, speed: homeTrip) {   // at rest spot
                if strolling { strolling = false; nextStroll = t + .random(in: Config.strollEvery) }
                facingLeft = pos.x > screen.midX           // face the screen middle
                updateChore(t, keyIdle)
            }
            if anyIdle >= Config.roamAfter { setMood(.roaming, t) }

        case .roaming:
            if anyIdle < 0.5 && !onBreak { setMood(.greeting, t) }  // you're back! (not on break)
            else { roam(t, dt) }

        case .greeting:
            let age = t - moodStart
            if age > Config.lineShownFor, bubble != nil { bubble = nil }   // hide line
            let startedTyping = age > Config.typingEndsGreetAfter && keyIdle < 0.3
            if age > Config.greetFor || startedTyping { setMood(.working, t) }
        }

        pickAnim(t)
        if window?.frame.origin != pos { window?.setFrameOrigin(pos) }  // move the window
    }

    private func setMood(_ m: Mood, _ t: Double) {
        mood = m
        moodStart = t
        moving = false
        trick = .none
        chore = .work
        bubble = m == .greeting ? Lines.back.randomElement() : nil
        if m == .roaming { typing = false }
        if m == .working {                          // 🏠 back to work (on an edge: right where it is)
            if onTop, let l = ledge { seat = freeSeat(l) - l.minX }
            planTripHome()
        }
    }

    // MARK: - work-mode breaks

    private func updateChore(_ t: Double, _ keyIdle: Double) {
        if typing { chore = .work; return }         // typing → laptop
        if chore != .work {
            if t > choreUntil { chore = .work }     // break over
            return
        }
        // quiet for a while + break is due → snack / cookie / sip
        guard keyIdle > Config.quietBeforeSnack, t > nextSnack else { return }
        let options: [(Chore, String)] = [(.snack, "snack"), (.cookie, "cookie"), (.sip, "sip")]
        guard let pick = options.filter({ sprites.has($0.1) }).randomElement() else { return }
        chore = pick.0
        choreUntil = t + .random(in: Config.snackFor)
        nextSnack = choreUntil + .random(in: Config.snackEvery)
    }

    // MARK: - which animation plays

    private func setAnim(_ wanted: String, _ t: Double, rate: Double = 1, paused: Bool = false, pick: Int? = nil) {
        // 🛟 missing animation → closest stand-in (never invisible)
        let stand = ["walk": "stroll", "stroll": "walk", "petting": "happy"]
        var name = wanted
        if !sprites.has(name) { name = stand[name].flatMap { sprites.has($0) ? $0 : nil } ?? "idle" }
        if name != anim { anim = name; animStart = t }  // restart on change
        animRate = rate
        animPaused = paused
        animPick = pick
    }

    private func pickAnim(_ t: Double) {
        // 🖐️ dangling, arms up
        if dragging { setAnim("jump", t, pick: 4); return }

        // 🪟 on its way up or down
        switch stand {
        case .crouch: setAnim("hop", t, pick: 1); return
        case .leap:   setAnim("hop", t, pick: 3); return
        case .onTop:  break
        }

        // 😤😭 reacting to something
        if let r = reaction { setAnim(r, t); return }

        // 🤖 claude needs you → wiggle for attention
        if claude == .needsYou && !moving { setAnim("happy", t); return }

        // 🥰 petting: happy → melts after a while → laughs if you rub
        if petAmount > 0.5 && !moving {
            if t < laughUntil { setAnim("laugh", t) }
            else if t - petStart > Config.meltAfter { setAnim("petting", t) }
            else { setAnim("happy", t) }
            return
        }

        // 🚶 walking somewhere
        if moving {
            let zoomies = trick == .special && mood == .roaming
            let hurry = min(3, max(1.9, Double(homeTrip / 35)))    // legs keep up going home (capped)
            setAnim(walkAnim, t, rate: zoomies ? 1.2 : (mood == .working && !strolling ? hurry : 1))
            return
        }

        switch mood {
        case .working:
            switch chore {
            case .work:
                if typing || claude == .working { setAnim("work", t) }              // typing along (you or claude)
                else if idle(.keyDown) < Config.pauseBeforeIdle { setAnim("work", t, paused: true) }  // short pause
                else { setAnim("idle", t) }                                         // just hanging out
            case .snack:  setAnim("snack", t)
            case .cookie: setAnim("cookie", t)
            case .sip:    setAnim("sip", t)
            }
        case .greeting:
            setAnim(t - moodStart < Config.lineShownFor + 1 ? "flower" : "wait", t)
        case .roaming:
            switch trick {
            case .hop:     setAnim("hop", t)
            case .flip:    setAnim("flip", t)
            case .jump:    setAnim("jump", t)
            case .nap:     setAnim("sleep", t)
            case .mug:     setAnim("mug", t)
            case .special: setAnim("bubbles", t)                // 🐙 (zoomies = moving)
            case .social:  setAnim(meetArrived ? meetSteps[min(meetStep, meetSteps.count - 1)].anim : "idle", t)
            default:       setAnim("idle", t)
            }
        }
    }

    // 🖼️ current frame + its scale (for the view)
    func spriteFrame() -> (image: CGImage, scale: CGFloat)? {
        let age = (now - animStart) * animRate
        guard let img = sprites.frame(anim, age: age, paused: animPaused, pick: animPick) else { return nil }
        return (img, SpriteSpecs.zoom * sprites.spec(anim).size)
    }

    var laughing: Bool { now < laughUntil }
    private(set) var lift: CGFloat = 1              // 🖐️ size while being carried (eases)

    // MARK: - movement

    // step straight toward p; true when arrived
    @discardableResult
    private func walk(toward p: CGPoint, _ dt: Double, speed: CGFloat = Config.walkSpeed) -> Bool {
        let dx = p.x - pos.x, dy = p.y - pos.y
        let d = hypot(dx, dy)
        if d < 2 { pos = p; moving = false; return true }
        let step = min(d, speed * CGFloat(dt))
        pos.x += dx / d * step
        pos.y += dy / d * step
        moving = true
        if abs(dx) > 1 { facingLeft = dx < 0 }      // face where it goes
        return false
    }

    // face the way it moved (ignores tiny sideways wobble)
    private func face(from prev: CGPoint, _ dt: Double) {
        let vx = (pos.x - prev.x) / CGFloat(max(dt, 0.001))
        if abs(vx) > Config.walkSpeed * 0.3 { facingLeft = vx < 0 }
    }

    // 🌊 stroll toward target along a gentle S-curve
    private func wander(_ dt: Double) -> Bool {
        let dx = target.x - pathStart.x, dy = target.y - pathStart.y
        let total = max(hypot(dx, dy), 1)
        let prev = pos
        pathDone = min(pathDone + Config.walkSpeed * CGFloat(dt), total)
        let s = pathDone / total                    // 0 start → 1 end
        let ux = dx / total, uy = dy / total        // along the line
        let sway = sin(s * .pi * waves) * waveAmp * sin(s * .pi)  // side-to-side, calm at both ends
        pos = CGPoint(x: pathStart.x + ux * pathDone - uy * sway,
                      y: pathStart.y + uy * pathDone + ux * sway)
        clampToScreen()
        moving = true
        face(from: prev, dt)
        if pathDone >= total { moving = false; return true }
        return false
    }

    // 🔄 walk one little circle
    private func circle(_ dt: Double) -> Bool {
        let prev = pos
        loopAngle += Double(Config.walkSpeed / loopRadius) * dt * loopDir
        pos = CGPoint(x: loopCenter.x + CGFloat(cos(loopAngle)) * loopRadius,
                      y: loopCenter.y + CGFloat(sin(loopAngle)) * loopRadius * 0.6)  // squashed = floor loop
        clampToScreen()
        moving = true
        face(from: prev, dt)
        if abs(loopAngle - loopStartAngle) >= 2 * .pi { moving = false; return true }
        return false
    }

    // 🦘 drift through the air while the sprite is airborne
    private func fly(_ a: String, age: Double, airborne: ClosedRange<Int>, _ dt: Double) {
        guard airborne.contains(Int(age * sprites.spec(a).fps)) else { return }
        pos.x += leap.dx * CGFloat(dt)
        pos.y += leap.dy * CGFloat(dt)
        let hit = clampToScreen()                   // bounce off edges
        if hit.x { leap.dx = -leap.dx; facingLeft = leap.dx < 0 }
        if hit.y { leap.dy = -leap.dy }
    }

    // random leap direction: mostly sideways, a bit up or down
    private func newLeap(speed: CGFloat) {
        let a = CGFloat.random(in: -0.6...0.6) + (Bool.random() ? 0 : .pi)  // left or right ±35°
        leap = CGVector(dx: cos(a) * speed, dy: onTop ? 0 : sin(a) * speed)
        facingLeft = leap.dx < 0
    }

    // frames 1…(last-1) = in the air
    private func middle(_ a: String) -> ClosedRange<Int> { 1...max(1, sprites.count(a) - 2) }

    // MARK: - 🪟 living on top of windows
    // It always stands on an edge: the front window's top, or the screen's bottom if no window has room.
    // Switching tabs/windows never drops it: it waits where it is, then makes one calm jump.

    private var petH: CGFloat { Config.petSize * SpriteSpecs.zoom }
    private var settled: Bool { if case .onTop = stand { return true } else { return false } }  // not mid-jump
    private var onTop: Bool { settled && ledge != nil }

    // visible area of the screen an edge is on
    private func area(_ l: Ledges.Ledge) -> CGRect {
        let p = CGPoint(x: (l.minX + l.maxX) / 2, y: l.y)
        return NSScreen.screens.first { NSMouseInRect(p, $0.frame, false) }?.visibleFrame ?? screen
    }

    // room to sit up there? (full-screen/maximized windows have none)
    private func fits(_ l: Ledges.Ledge) -> Bool {
        let s = screen
        return l.y > s.minY + 80 && l.y + petH < s.maxY &&           // not on the floor, not under the menu bar
            min(l.maxX, s.maxX) - max(l.minX, s.minX) > petH * 2.2   // wide enough, on this screen
    }

    // how far left/right it can stand on that edge (as window-origin x)
    private func lane(_ l: Ledges.Ledge) -> ClosedRange<CGFloat> {
        let s = area(l)
        let lo = max(l.minX, s.minX) + petH / 2 - Config.windowW / 2
        let hi = min(l.maxX, s.maxX) - petH / 2 - Config.windowW / 2
        return lo...max(lo, hi)
    }

    // feet height on that edge (never up under the menu bar)
    private func standY(_ l: Ledges.Ledge) -> CGFloat { min(l.y - 1, area(l).maxY - petH) }

    // resting place on that edge
    private func seatSpot(_ l: Ledges.Ledge) -> CGPoint {
        let r = lane(l)
        return CGPoint(x: min(max(l.minX + seat, r.lowerBound), r.upperBound), y: standY(l))
    }

    // 🏠 where it rests: its seat, or where you dropped it
    private var restSpot: CGPoint {
        if onTop, let l = ledge { return seatSpot(l) }
        return home
    }

    func makeRoom() { reseat = true }               // someone joined or left → pick seats again

    // 💺 closest free seat to where it is now (evenly spaced when crowded)
    private func freeSeat(_ l: Ledges.Ledge) -> CGFloat {
        let r = lane(l), width = r.upperBound - r.lowerBound
        let wish = min(max(pos.x, r.lowerBound), r.upperBound)
        let all = friends()
        let taken: [CGFloat] = all.compactMap { f in
            guard let theirs = f.ledge, theirs.id == l.id else { return nil }
            return f.seatSpot(theirs).x
        }
        func closest(_ spots: [CGFloat], gap: CGFloat) -> CGFloat? {
            spots.filter { x in r.contains(x) && taken.allSatisfy { abs($0 - x) > gap } }
                .min { abs($0 - wish) < abs($1 - wish) }
        }
        if !all.isEmpty, width < petH * 1.35 * CGFloat(all.count) {      // crowded → fixed, even spots
            let step = width / CGFloat(all.count)
            let spots = (0...all.count).map { r.lowerBound + step * CGFloat($0) }
            if let x = closest(spots, gap: step * 0.5) { return x }
        }
        for squeeze: CGFloat in [0.9, 0.7, 0.5, 0.35, 0.2] {
            let gap = petH * squeeze
            let spots: [CGFloat] = [wish, r.lowerBound, r.upperBound] + taken.map { $0 - gap } + taken.map { $0 + gap }
            if let x = closest(spots, gap: gap - 0.5) { return x }
        }
        return wish
    }

    private func jumpTo(_ l: Ledges.Ledge, _ t: Double) {
        ledge = l
        seat = freeSeat(l) - l.minX
        let to = seatSpot(l), d = hypot(to.x - pos.x, to.y - pos.y)
        leapTime = min(max(Double(d) / Config.jumpSpeed, 0.45), 2.2)  // farther = longer flight
        leapHeight = 20 + min(d, 500) * 0.1
        if abs(to.x - pos.x) > 1 { facingLeft = to.x < pos.x }
        moving = false
        strolling = false
        stand = .crouch(until: t + 0.35)
    }

    // 🔁 a new window took over at the same height (another tab) → keep standing, no jump
    private func sameEdge(_ new: Ledges.Ledge) -> Bool {
        guard let old = ledge, !new.isFloor, !old.isFloor, onTop else { return false }
        return abs(new.y - old.y) <= 3 && lane(new).contains(pos.x)
    }

    // keep up with its edge; true while jumping (everything else waits)
    private func updateStand(_ t: Double, _ dt: Double) -> Bool {
        guard Config.sitOnWindows, let main = NSScreen.main else { return false }
        let holding = NSEvent.pressedMouseButtons != 0              // you may be dragging a window

        // 👀 best place right now: front-most window with room, else the bottom of the screen
        if t - lastScan > 0.25 {
            lastScan = t
            let best = Ledges.all().first(where: fits) ?? Ledges.floor(main)
            if best.id != wanted?.id { wantedSince = t }
            wanted = best
            if best.id != ledge?.id, sameEdge(best), let old = ledge {
                seat += old.minX - best.minX                         // same place, new window
                ledge = best
                clampToScreen()
            }
        }

        // 🏄 ride along when its window moves (window gone → just wait here, it'll jump in a moment)
        if let old = ledge, t < followUntil || holding || lastScan == t,
           let new = Ledges.find(old.id), new.maxX - new.minX > petH * 1.2,
           new.minX != old.minX || new.maxX != old.maxX || new.y != old.y {
            followUntil = t + 1
            ledge = new
            let moved = abs((new.maxX - new.minX) - (old.maxX - old.minX)) < 1  // moved, not resized
            if !moved { reseat = true }
            if onTop {
                let dx = moved ? new.minX - old.minX : 0
                pos.x += dx; target.x += dx; pathStart.x += dx
                target.y = standY(new); pathStart.y = standY(new)
                clampToScreen()                                      // stay on its edge
            }
        }

        switch stand {
        case .onTop:
            if reseat, t > followUntil, let l = ledge {              // done resizing → spread out again
                reseat = false
                seat = freeSeat(l) - l.minX
                planTripHome()
            }
            let wait = Config.windowSettle + Double(slot) * 0.15     // ⏳ let you settle; they go one by one
            guard let w = wanted, w.id != ledge?.id, t - wantedSince > wait,
                  !holding, t > followUntil, t >= reactUntil else { return false }
            jumpTo(w, t)

        case .crouch(let until):
            if t > until { stand = .leap(from: pos, start: t) }

        case .leap(let from, let start):
            guard let l = ledge else { stand = .onTop; break }
            let to = seatSpot(l)                                     // (window may be moving)
            let k = min((t - start) / leapTime, 1)
            let e = CGFloat(k * k * (3 - 2 * k))                     // slow start, soft landing
            pos.x = from.x + (to.x - from.x) * e
            pos.y = from.y + (to.y - from.y) * e + CGFloat(sin(k * .pi)) * leapHeight  // arc
            if k >= 1 {
                stand = .onTop
                nextStroll = t + .random(in: 3...8)                  // settle first, then walk around
                trick = .none                                        // old plans were for the last place
                facingLeft = pos.x > area(l).midX                    // look toward the middle
            }
        }
        return !settled
    }

    // 🚶 off to a new seat on the same window
    private func startStroll(_ t: Double) {
        guard let l = ledge else { return }
        let r = lane(l), gap = petH * 0.9
        let there = friends().filter { $0.onTop && $0.ledge?.id == l.id }
        let taken = there.map { $0.seatSpot(l).x }
        nextStroll = t + .random(in: Config.strollEvery)
        // a few random spots nearby → first one that's free
        let tries = (0..<12).map { _ in pos.x + .random(in: Config.strollFar) * (Bool.random() ? 1 : -1) }
        if let x = tries.first(where: { x in r.contains(x) && taken.allSatisfy { abs($0 - x) > gap } }) {
            strollTo(x, l)
        } else if let friend = there.filter({ $0.canStroll }).randomElement() {   // too crowded → swap places
            let mine = seatSpot(l).x, theirs = friend.seatSpot(l).x
            strollTo(theirs, l)
            friend.strollTo(mine, l)
        }
    }

    private func strollTo(_ x: CGFloat, _ l: Ledges.Ledge) {
        seat = x - l.minX
        strolling = true
        walkAnim = "stroll"
        homeTrip = Config.walkSpeed
    }

    // free for a walk? (not eating, being petted, or calling you)
    private var canStroll: Bool {
        mood == .working && onTop && wanted?.id == ledge?.id && !strolling && !moving && !dragging && !petted && !menuOpen
            && reaction == nil && chore == .work && claude != .needsYou
    }

    // get to its rest spot in homeTime, from anywhere
    private func planTripHome() {
        strolling = false
        walkAnim = "stroll"
        let h = restSpot
        homeTrip = max(hypot(h.x - pos.x, h.y - pos.y) / CGFloat(Config.homeTime), 20)
    }

    // MARK: - roaming tricks

    private func roam(_ t: Double, _ dt: Double) {
        let age = t - trickStart
        var done = false
        switch trick {
        case .none:
            done = true
        case .walk:
            done = wander(dt)
        case .loop:
            done = circle(dt)
        case .hop:                                  // 🐇 3 hops; moves only while in the air (frames 2–5)
            let len = sprites.duration("hop")
            fly("hop", age: age.truncatingRemainder(dividingBy: len), airborne: 2...5, dt)
            done = age > len * 3
        case .flip:                                 // 🤸 flips across
            fly("flip", age: age, airborne: middle("flip"), dt)
            done = age > sprites.duration("flip")
        case .jump:                                 // 😵 big leap, dizzy landing
            fly("jump", age: age, airborne: middle("jump"), dt)
            done = age > sprites.duration("jump")
        case .nap, .mug:
            done = t > trickEnd
        case .social:
            if !meetArrived {
                if walk(toward: target, dt, speed: meetSpeed) {    // made it over
                    meetArrived = true
                    facingLeft = meetFaceLeft                      // look at each other
                    meetStepEnd = t + meetSteps[0].secs
                }
            } else if t > meetStepEnd {
                meetStep += 1                                      // next step, or done
                if meetStep < meetSteps.count { meetStepEnd = t + meetSteps[meetStep].secs } else { done = true }
            }
        case .special:
            if sprites.has("bubbles") {
                done = t > trickEnd                 // 🐙 bubbles
            } else {
                done = walk(toward: target, dt, speed: Config.rollSpeed)  // 💨 zoomies across
            }
        case .peek:
            if walk(toward: target, dt) {
                if trickEnd == 0 { trickEnd = t + Config.peekFor }  // start peeking
                facingLeft = peekSide > 0           // look back at screen
                done = t > trickEnd
            }
        }
        if done { pickTrick(t) }
    }

    // 🎲 choose the next trick
    private func pickTrick(_ t: Double) {
        var bag: [(Trick, Int)] = [
            (.walk, 28), (.loop, 8), (.hop, 14), (.flip, 10), (.jump, 10),
            (.nap, 10), (.special, 10), (.peek, 8), (.mug, 10),
        ]
        if onTop { bag.removeAll { $0.0 == .loop || ($0.0 == .peek && ledge?.isFloor != true) } }  // no room on an edge
        var roll = Int.random(in: 0..<bag.reduce(0) { $0 + $1.1 })
        var next = Trick.walk
        for (option, weight) in bag {
            if roll < weight { next = option; break }
            roll -= weight
        }
        if next == trick { next = .walk }           // no repeats

        moving = false
        trick = next
        trickStart = t
        trickEnd = 0
        walkAnim = sprites.has("walk") && Bool.random() ? "walk" : "stroll"
        let s = screen

        switch next {
        case .walk:
            target = randomSpot()
            pathStart = pos
            pathDone = 0
            waves = CGFloat(Int.random(in: 1...3))  // 1–3 S-bends
            waveAmp = onTop ? 0 : .random(in: 25...60) * (Bool.random() ? 1 : -1)  // straight along a window
        case .loop:
            loopRadius = .random(in: 40...70)
            loopDir = Bool.random() ? 1 : -1
            loopStartAngle = .pi                    // start on the circle's left side
            loopAngle = loopStartAngle
            loopCenter = CGPoint(x: pos.x + loopRadius, y: pos.y)
        case .hop:
            newLeap(speed: 110)
        case .flip:
            newLeap(speed: 130)
        case .jump:
            newLeap(speed: 120)
        case .nap:
            trickEnd = t + .random(in: Config.napFor)
        case .mug:
            trickEnd = t + sprites.duration("mug") * Config.mugPeeks
        case .special:
            if sprites.has("bubbles") {
                trickEnd = t + Config.bubblesFor
            } else {
                walkAnim = sprites.has("slide") ? "slide" : "hop"  // 🐧 belly slide · others run
                let r = onTop ? ledge.map(lane) ?? minX...maxX : minX...maxX
                target = CGPoint(x: pos.x < (r.lowerBound + r.upperBound) / 2 ? r.upperBound : r.lowerBound, y: pos.y)  // dash to the other side
            }
        case .peek:
            peekSide = Bool.random() ? 1 : -1
            let w = Config.windowW
            let x = peekSide > 0 ? s.maxX - w / 2 : s.minX - w / 2      // half off-screen
            target = CGPoint(x: x, y: onTop ? s.minY : .random(in: s.minY...(s.maxY - Config.windowH)))
        case .none, .social:
            break
        }
    }

    // MARK: - mouse (petting)

    private func trackMouse(_ t: Double, _ dt: Double) {
        let m = NSEvent.mouseLocation
        let inside = petRect.contains(m)

        if inside != petted && !dragging {          // keep grip while carrying
            petted = inside
            if inside { petStart = t }
            window?.ignoresMouseEvents = !inside    // only grab clicks on the pet
        }

        // back-and-forth rubbing → laugh
        if inside {
            let dx = m.x - lastMouseX
            if abs(dx) > 2 {
                let dir: CGFloat = dx > 0 ? 1 : -1
                if dir != lastDir { rubs.append(t); lastDir = dir }
            }
        }
        lastMouseX = m.x
        rubs.removeAll { t - $0 > 1.2 }
        if rubs.count >= 4 { laughUntil = t + Config.laughFor }

        // ease in/out so a quick brush doesn't flicker
        petAmount += ((inside ? 1 : 0) - petAmount) * min(1, dt * 8)
    }
}
