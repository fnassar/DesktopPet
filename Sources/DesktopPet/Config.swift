import CoreGraphics

// 🎛️ knobs to tweak (all times in seconds)
enum Config {
    // ⌨️ you
    static let roamAfter: Double = 120          // idle this long → pets roam
    static let typingCountsFor: Double = 3      // after a key, still "typing"

    // 💻 work mode
    static let pauseBeforeIdle: Double = 16     // not typing this long → laptop away, idle pose
    static let quietBeforeSnack: Double = 8     // not typing this long → snack/sip break allowed
    static let snackFor: ClosedRange<Double> = 12...24    // how long a break lasts
    static let snackEvery: ClosedRange<Double> = 30...80  // gap between breaks
    static let firstSnackAfter: Double = 40     // after launch

    // 👋 greeting (you come back)
    static let greetFor: Double = 14            // waits this long for a click
    static let lineShownFor: Double = 5         // "you're back" bubble
    static let typingEndsGreetAfter: Double = 3 // typing this far into greeting → back to work

    // 🥰 petting
    static let meltAfter: Double = 6            // hover this long → melts
    static let laughFor: Double = 3             // after back-and-forth rubbing
    static let dragGrow: CGFloat = 1            // size while you carry it (1 = normal)

    // 😴 roaming tricks
    static let napFor: ClosedRange<Double> = 16...28
    static let mugPeeks: Double = 4             // times it peeks out of the mug
    static let peekFor: Double = 6              // half off-screen
    static let bubblesFor: Double = 7

    // 🪟 living on top of your front window
    static let sitOnWindows = true              // false = always stay where you drop it
    static let windowSettle: Double = 1         // stays put this long after you switch windows, then jumps
    static let jumpSpeed: Double = 320          // pts/sec jumping between windows (lower = floatier)
    static let strollEvery: ClosedRange<Double> = 8...22       // rest between walks up there
    static let strollFar: ClosedRange<CGFloat> = 60...220      // pts per walk

    // 🤝 two pets
    static let meetEvery: ClosedRange<Double> = 60...150   // gap between meet-ups
    static let meetSpeed: CGFloat = 60          // pts/sec walking over to meet
    static let jealousAfter: Double = 4         // petting one this long → the other gets jealous

    // 🎞️ animation
    static let animSpeed: Double = 1.3          // all sprite animations (1 = original, higher = faster)

    // 🚶 movement
    static let walkSpeed: CGFloat = 22          // pts/sec roaming
    static let homeTime: Double = 1             // back to rest spot, from anywhere
    static let rollSpeed: CGFloat = 130         // zoomies pts/sec
    static let fps: Double = 60                 // brain ticks per sec

    // 😤 reactions
    static let reactFor: Double = 8             // angry/cry/laugh/happy plays this long
    static let failWindow: Double = 15 * 60     // 3 fails within this → cry
    static let claudeForgetAfter: Double = 30 * 60  // 🤖 badge/bubble clears itself if a hook was missed

    // 🤖 "claude needs you" goes away once you're in one of these apps
    static let claudeApps = ["com.apple.Terminal", "com.microsoft.VSCode", "com.anthropic.claudefordesktop"]
    static let claudeAskMin: Double = 2         // but always shows at least this long

    // 🕔 "don't quit work early" check
    static let workApps = ["com.microsoft.VSCode"]  // bundle IDs that count as work
    static let workEndsAt = 17                  // 5pm (24h clock)
    static let workDays = [1, 2, 3, 4, 5]       // 1 = Sunday … 7 = Saturday → Sun–Thu

    // 🍅 focus sessions + ☕ breaks
    static let focusMinutes = [25, 50]          // focus choices in the menu
    static let shortBreakMinutes = 5            // between focus sessions
    static let longBreakMinutes = 15            // every few sessions
    static let longBreakEvery = 4               // sessions before a long break
    static let deepDiveQuiet: Double = 30       // focus over but typed within this → wait for a pause
    static let breakMinutes = [5, 10, 15]       // one-off break choices
    static let breakSound = "Glass"             // macOS sound: Glass, Ping, Hero, Purr, Pop…

    // 📐 layout
    static let petSize: CGFloat = 120           // pet box before zoom
    static let bubbleSpace: CGFloat = 44        // room above pet for bubble
    static let windowW: CGFloat = 160           // pet window width
    static let windowH: CGFloat = petSize + bubbleSpace
}

// 💬 things it says (edit freely)
enum Lines {
    static let back = ["you're back"]           // when you return
}
