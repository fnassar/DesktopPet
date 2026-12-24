import SwiftUI

// ✊✋✌️ rock paper scissors
struct RPSView: View {
    let theme: Theme
    let petMark: String

    @State private var mine: Int?          // your pick
    @State private var theirs: Int?        // pet's pick
    @State private var shaking = false     // "rock… paper…"
    @State private var status = "pick one"
    @State private var you = 0
    @State private var them = 0

    private let hands = ["✊", "✋", "✌️"]

    var body: some View {
        VStack(spacing: 22) {
            ScoreRow(you: you, them: them, petMark: petMark)

            // the face-off
            HStack(spacing: 44) {
                handBox(label: "you", hand: mine.map { hands[$0] } ?? "❔")
                Text("vs").font(.system(size: 18, weight: .bold, design: .rounded)).opacity(0.6)
                handBox(label: petMark, hand: shaking ? "✊" : (theirs.map { hands[$0] } ?? "❔"))
                    .offset(y: shaking ? -10 : 0)                       // bounce while shaking
                    .animation(shaking ? .easeInOut(duration: 0.15).repeatForever() : .default,
                               value: shaking)
            }

            Text(status).font(.system(.title3, design: .rounded).weight(.semibold))

            // your choices
            HStack(spacing: 14) {
                ForEach(0..<3, id: \.self) { i in
                    Button { play(i) } label: {
                        Text(hands[i])
                            .font(.system(size: 36))
                            .frame(width: 84, height: 70)
                            .background(RoundedRectangle(cornerRadius: 16).fill(theme.cell))
                    }
                    .buttonStyle(.plain)
                    .disabled(shaking)
                }
            }
        }
    }

    private func handBox(label: String, hand: String) -> some View {
        VStack(spacing: 6) {
            Text(label).font(.system(size: 14, weight: .medium, design: .rounded)).opacity(0.7)
            Text(hand).font(.system(size: 64))
        }
    }

    // 👊 play a round
    private func play(_ i: Int) {
        mine = i
        theirs = nil
        shaking = true
        status = "…"
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
            let p = Int.random(in: 0..<3)
            shaking = false
            theirs = p
            switch (i - p + 3) % 3 {            // 0 tie, 1 you win, 2 pet wins
            case 0: status = "tie"
            case 1: you += 1; status = "you win"
            default: them += 1; status = "\(petMark) wins"
            }
        }
    }
}
