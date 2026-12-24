import SwiftUI

// ❌⭕ tic-tac-toe vs pet
struct TicTacToeView: View {
    let theme: Theme
    let petMark: String

    @State private var board = Array(repeating: "", count: 9)  // "", "X", "O"
    @State private var status = "your turn"
    @State private var over = false
    @State private var busy = false            // pet thinking
    @State private var winLine: [Int] = []
    @State private var you = 0
    @State private var them = 0

    // all 8 winning lines
    private static let lines = [[0, 1, 2], [3, 4, 5], [6, 7, 8],
                                [0, 3, 6], [1, 4, 7], [2, 5, 8],
                                [0, 4, 8], [2, 4, 6]]

    var body: some View {
        VStack(spacing: 16) {
            ScoreRow(you: you, them: them, petMark: petMark)
            Text(status).font(.system(.title3, design: .rounded).weight(.semibold))

            // 3×3 grid
            VStack(spacing: 8) {
                ForEach(0..<3, id: \.self) { r in
                    HStack(spacing: 8) {
                        ForEach(0..<3, id: \.self) { col in cell(r * 3 + col) }
                    }
                }
            }

            Button("new game", action: reset).buttonStyle(PlayButton(theme: theme))
        }
    }

    private func cell(_ i: Int) -> some View {
        Button { tap(i) } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(winLine.contains(i) ? theme.accent.opacity(0.55) : theme.cell)
                if !board[i].isEmpty {
                    Text(board[i] == "X" ? "✕" : petMark)
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                        .transition(.scale.combined(with: .opacity))  // pop in
                }
            }
            .frame(width: 86, height: 86)
        }
        .buttonStyle(.plain)
    }

    // 👆 your move
    private func tap(_ i: Int) {
        guard !over, !busy, board[i].isEmpty else { return }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { board[i] = "X" }
        if finish() { return }

        busy = true
        status = "\(petMark) is thinking…"
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {   // fake think time
            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { board[petPick()] = "O" }
            busy = false
            if !finish() { status = "your turn" }
        }
    }

    // returns winner mark + its line
    private func winner(_ b: [String]) -> (String, [Int])? {
        for l in Self.lines where !b[l[0]].isEmpty && b[l[0]] == b[l[1]] && b[l[1]] == b[l[2]] {
            return (b[l[0]], l)
        }
        return nil
    }

    // ✅ check end of game
    private func finish() -> Bool {
        if let w = winner(board) {
            winLine = w.1
            over = true
            if w.0 == "X" { you += 1; status = "you win 🎉" } else { them += 1; status = "\(petMark) wins" }
            return true
        }
        if !board.contains("") { over = true; status = "tie"; return true }
        return false
    }

    // 🤖 pet's move: smart-ish but beatable
    private func petPick() -> Int {
        let open = board.indices.filter { board[$0].isEmpty }
        func winningMove(_ mark: String) -> Int? {
            open.first { i in var b = board; b[i] = mark; return winner(b) != nil }
        }
        if let i = winningMove("O") { return i }                     // win if it can
        if Int.random(in: 0..<5) > 0, let i = winningMove("X") { return i }  // usually blocks
        if Int.random(in: 0..<4) == 0 { return open.randomElement()! }       // silly move
        if open.contains(4) { return 4 }                             // center
        return [0, 2, 6, 8].filter(open.contains).randomElement() ?? open.randomElement()!
    }

    private func reset() {
        withAnimation { board = Array(repeating: "", count: 9) }
        winLine = []
        over = false
        busy = false
        status = "your turn"
    }
}
