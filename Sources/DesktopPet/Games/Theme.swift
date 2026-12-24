import SwiftUI

// 🎨 colors per pet
struct Theme {
    let bgTop, bgBottom: Color     // background gradient
    let card: Color                // panels
    let cell: Color                // empty game cells
    let accent, onAccent: Color    // buttons
    let text: Color
    let ship, hit, miss: Color     // battleship
    let particle: Color            // floating background bits

    var dark: Bool { text == .white }   // white text = dark background

    static func of(_ c: Critter) -> Theme {
        switch c {
        case .hamster: cozy
        case .octopus: ocean
        case .bunny:   blossom
        case .fox:     autumn
        case .panda:   bamboo
        case .penguin: ice
        }
    }

    // 🌊 octopus
    static let ocean = Theme(
        bgTop: Color(red: 0.04, green: 0.16, blue: 0.40),
        bgBottom: Color(red: 0.0, green: 0.42, blue: 0.58),
        card: .white.opacity(0.10),
        cell: Color(red: 0.12, green: 0.36, blue: 0.62).opacity(0.85),
        accent: Color(red: 0.45, green: 0.92, blue: 0.95),
        onAccent: Color(red: 0.03, green: 0.18, blue: 0.35),
        text: .white,
        ship: Color(red: 0.62, green: 0.58, blue: 0.98),
        hit: Color(red: 1.0, green: 0.45, blue: 0.45),
        miss: .white.opacity(0.55),
        particle: .white.opacity(0.25))

    // 🧡 hamster
    static let cozy = Theme(
        bgTop: Color(red: 1.0, green: 0.95, blue: 0.86),
        bgBottom: Color(red: 0.98, green: 0.82, blue: 0.66),
        card: .white.opacity(0.45),
        cell: Color(red: 0.99, green: 0.89, blue: 0.76),
        accent: Color(red: 0.86, green: 0.5, blue: 0.26),
        onAccent: .white,
        text: Color(red: 0.36, green: 0.22, blue: 0.12),
        ship: Color(red: 0.76, green: 0.52, blue: 0.32),
        hit: Color(red: 0.9, green: 0.33, blue: 0.3),
        miss: Color(red: 0.6, green: 0.48, blue: 0.38).opacity(0.6),
        particle: Color(red: 0.86, green: 0.5, blue: 0.26).opacity(0.2))

    // 🌸 bunny
    static let blossom = Theme(
        bgTop: Color(red: 1.0, green: 0.95, blue: 0.97),
        bgBottom: Color(red: 0.97, green: 0.8, blue: 0.87),
        card: .white.opacity(0.45),
        cell: Color(red: 0.99, green: 0.88, blue: 0.92),
        accent: Color(red: 0.78, green: 0.3, blue: 0.48),
        onAccent: .white,
        text: Color(red: 0.38, green: 0.16, blue: 0.26),
        ship: Color(red: 0.72, green: 0.52, blue: 0.8),
        hit: Color(red: 0.88, green: 0.25, blue: 0.3),
        miss: Color(red: 0.55, green: 0.38, blue: 0.46).opacity(0.6),
        particle: Color(red: 0.78, green: 0.3, blue: 0.48).opacity(0.2))

    // 🍂 fox
    static let autumn = Theme(
        bgTop: Color(red: 0.36, green: 0.16, blue: 0.12),
        bgBottom: Color(red: 0.72, green: 0.33, blue: 0.14),
        card: .white.opacity(0.12),
        cell: Color(red: 0.55, green: 0.27, blue: 0.16).opacity(0.85),
        accent: Color(red: 1.0, green: 0.8, blue: 0.42),
        onAccent: Color(red: 0.32, green: 0.14, blue: 0.08),
        text: .white,
        ship: Color(red: 0.98, green: 0.68, blue: 0.36),
        hit: Color(red: 1.0, green: 0.36, blue: 0.32),
        miss: .white.opacity(0.55),
        particle: Color(red: 1.0, green: 0.8, blue: 0.42).opacity(0.3))

    // 🎋 panda
    static let bamboo = Theme(
        bgTop: Color(red: 0.94, green: 0.98, blue: 0.92),
        bgBottom: Color(red: 0.72, green: 0.87, blue: 0.7),
        card: .white.opacity(0.45),
        cell: Color(red: 0.84, green: 0.93, blue: 0.8),
        accent: Color(red: 0.24, green: 0.48, blue: 0.27),
        onAccent: .white,
        text: Color(red: 0.13, green: 0.24, blue: 0.15),
        ship: Color(red: 0.36, green: 0.4, blue: 0.42),
        hit: Color(red: 0.88, green: 0.32, blue: 0.3),
        miss: Color(red: 0.36, green: 0.48, blue: 0.38).opacity(0.6),
        particle: Color(red: 0.24, green: 0.48, blue: 0.27).opacity(0.2))

    // 🧊 penguin
    static let ice = Theme(
        bgTop: Color(red: 0.93, green: 0.97, blue: 1.0),
        bgBottom: Color(red: 0.68, green: 0.83, blue: 0.95),
        card: .white.opacity(0.45),
        cell: Color(red: 0.82, green: 0.91, blue: 0.98),
        accent: Color(red: 0.2, green: 0.38, blue: 0.62),
        onAccent: .white,
        text: Color(red: 0.12, green: 0.2, blue: 0.34),
        ship: Color(red: 0.95, green: 0.62, blue: 0.25),
        hit: Color(red: 0.88, green: 0.3, blue: 0.32),
        miss: Color(red: 0.35, green: 0.45, blue: 0.58).opacity(0.6),
        particle: Color(red: 0.2, green: 0.38, blue: 0.62).opacity(0.2))
}

// 🔘 pill button
struct PlayButton: ButtonStyle {
    let theme: Theme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold, design: .rounded))
            .padding(.horizontal, 18)
            .padding(.vertical, 8)
            .background(Capsule().fill(theme.accent))
            .foregroundStyle(theme.onAccent)
            .scaleEffect(configuration.isPressed ? 0.93 : 1)            // squish on press
            .animation(.spring(response: 0.25), value: configuration.isPressed)
    }
}

// 🏆 "you 2 · 🐙 1"
struct ScoreRow: View {
    let you: Int, them: Int, petMark: String

    var body: some View {
        Text("you \(you)  ·  \(petMark) \(them)")
            .font(.system(size: 13, weight: .medium, design: .rounded))
            .opacity(0.75)
    }
}

// 🫧 animated background
struct GamesBackground: View {
    let theme: Theme

    var body: some View {
        ZStack {
            LinearGradient(colors: [theme.bgTop, theme.bgBottom], startPoint: .top, endPoint: .bottom)
            TimelineView(.animation(minimumInterval: 1 / 30)) { tl in
                Canvas { ctx, size in
                    let t = tl.date.timeIntervalSinceReferenceDate
                    for i in 0..<18 {
                        let seed = Double(i) * 12.9898                 // fake-random per bubble
                        let speed = 14 + (seed * 7).truncatingRemainder(dividingBy: 20)
                        let r = 3 + seed.truncatingRemainder(dividingBy: 6)
                        let x = (sin(seed) * 0.5 + 0.5) * size.width + sin(t * 0.6 + seed) * 12
                        let y = size.height + 20 - (t * speed + seed * 40)
                            .truncatingRemainder(dividingBy: size.height + 40)  // rise + loop
                        ctx.stroke(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                                   with: .color(theme.particle), lineWidth: 1.2)
                    }
                }
            }
        }
        .ignoresSafeArea()
    }
}
