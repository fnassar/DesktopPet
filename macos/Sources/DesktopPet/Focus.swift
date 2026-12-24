import AppKit

// 🍅 focus sessions: focus → break → focus … (pomodoro)
// deep dive: if you're still typing when focus ends, the break waits until you pause
@MainActor
final class Focus {
    enum Phase: Equatable {
        case off
        case focus(ends: Date)          // working, counting down
        case overtime(since: Date)      // time's up but you're in the zone
        case rest(ends: Date)           // break, pets roam
    }

    private(set) var phase: Phase = .off { didSet { onChange?(phase) } }
    var onChange: ((Phase) -> Void)?    // app updates the pets

    private var focusMinutes = 0        // 0 = single break (no cycle)
    private var round = 0               // focus sessions finished
    private var timer: Timer?

    // ▶️ start cycling: focus for `minutes`, breaks in between
    func startFocus(minutes: Int) {
        focusMinutes = minutes
        phase = .focus(ends: Date().addingTimeInterval(Double(minutes) * 60))
        run()
    }

    // ☕ a break right now (from a cycle, or just one on its own)
    func startBreak(minutes: Int? = nil) {
        let long = round > 0 && round % Config.longBreakEvery == 0
        let m = minutes ?? (long ? Config.longBreakMinutes : Config.shortBreakMinutes)
        phase = .rest(ends: Date().addingTimeInterval(Double(m) * 60))
        run()
    }

    // 💼 skip the rest of the break
    func backToWork() {
        focusMinutes > 0 ? startFocus(minutes: focusMinutes) : stop()
    }

    // ⏹️ end everything
    func stop() {
        timer?.invalidate()
        timer = nil
        focusMinutes = 0
        round = 0
        phase = .off
    }

    // MARK: - clock

    private func run() {
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
    }

    private func tick() {
        let now = Date()
        switch phase {
        case .off:
            break
        case .focus(let ends) where now >= ends:
            round += 1
            if typingRecently { phase = .overtime(since: ends) }   // 🔥 in the zone → don't interrupt
            else { ping(); startBreak() }
        case .overtime:
            if !typingRecently { ping(); startBreak() }             // paused → now take the break
        case .rest(let ends) where now >= ends:
            ping()
            backToWork()
        default:
            break
        }
    }

    // typed within the last deepDiveQuiet secs?
    private var typingRecently: Bool {
        CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown) < Config.deepDiveQuiet
    }

    private func ping() { NSSound(named: Config.breakSound)?.play() }
}
