import SwiftUI

// 🖼️ what's inside the pet window
struct PetView: View {
    @ObservedObject var brain: PetBrain

    var body: some View {
        ZStack(alignment: .top) {
            // 🎞️ redraw every frame (uses the whole window so jumps can go high)
            TimelineView(.animation(minimumInterval: 1 / Config.fps)) { tl in
                SpriteCanvas(brain: brain, t: tl.date.timeIntervalSinceReferenceDate)
            }

            // 💬 speech bubble on top
            if brain.speaks, let text = brain.bubble ?? (brain.claude == .needsYou ? "claude needs you" : nil) {
                SpeechBubble(text: text)
                    .padding(.top, 6)
                    .transition(.scale(scale: 0.5, anchor: .bottom).combined(with: .opacity))
            }

            // 🏷️ badge (🍅 timer, ☕ break, 🤖 claude…) just above its head
            if let b = brain.badge ?? (brain.claude == .working ? Badge(icon: "🤖") : nil) {
                VStack {
                    Spacer(minLength: 0)
                    BadgePill(badge: b)
                        .padding(.bottom, Config.petSize * SpriteSpecs.zoom + 4)
                }
                .transition(.scale(scale: 0.5, anchor: .bottom).combined(with: .opacity))
            }
        }
        .frame(width: Config.windowW, height: Config.windowH)
        .animation(.spring(response: 0.35, dampingFraction: 0.6), value: brain.bubble)
        .animation(.spring(response: 0.35, dampingFraction: 0.6), value: brain.badge)
        .animation(.spring(response: 0.35, dampingFraction: 0.6), value: brain.claude)
    }
}

// 🏷️ what a badge shows
struct Badge: Equatable {
    var icon: String
    var ends: Date? = nil           // count down to this ("12:34")
    var since: Date? = nil          // count up from this ("+2:10")
}

// 🖼️ draws the current sprite frame
struct SpriteCanvas: View {
    let brain: PetBrain
    let t: Double

    var body: some View {
        Canvas { ctx, size in
            guard let f = brain.spriteFrame() else { return }
            let w = CGFloat(f.image.width) * f.scale * brain.lift   // size on screen (bigger when held)
            let h = CGFloat(f.image.height) * f.scale * brain.lift
            let foot = SpriteSpecs.footPad * f.scale * brain.lift  // feet on the ground
            let joy = brain.laughing ? -abs(sin(t * 10)) * 5 : 0  // happy bounce
            let sway = brain.dragging ? sin(t * 7) * 8 : 0        // dangling

            var c = ctx
            c.translateBy(x: size.width / 2, y: size.height - h / 2 + foot + joy)  // pivot = body center
            c.rotate(by: .degrees(sway))
            c.scaleBy(x: brain.facingLeft ? -1 : 1, y: 1)                  // sprites face right
            c.draw(Image(decorative: f.image, scale: 1).interpolation(.high),
                   in: CGRect(x: -w / 2, y: -h / 2, width: w, height: h))
        }
    }
}

// 💬 rounded bubble
struct SpeechBubble: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .semibold, design: .rounded))
            .foregroundStyle(Color(white: 0.2))
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(
                Capsule()
                    .fill(.white)
                    .shadow(color: .black.opacity(0.18), radius: 3, y: 1))
    }
}

// ⏱️ "🍅 12:34" / "🍅 +2:10" / "🤖" pill that ticks every second
struct BadgePill: View {
    let badge: Badge

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { tl in
            Text(label(at: tl.date))
                .font(.system(size: 12, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(Color(white: 0.2))
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill(.white)
                        .shadow(color: .black.opacity(0.18), radius: 3, y: 1))
        }
    }

    private func label(at now: Date) -> String {
        func clock(_ s: Int) -> String { String(format: "%d:%02d", s / 60, s % 60) }
        if let e = badge.ends { return "\(badge.icon) \(clock(max(0, Int(e.timeIntervalSince(now).rounded(.up)))))" }
        if let s = badge.since { return "\(badge.icon) +\(clock(max(0, Int(now.timeIntervalSince(s)))))" }
        return badge.icon
    }
}
