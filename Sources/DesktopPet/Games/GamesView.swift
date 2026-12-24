import SwiftUI

// 🎮 game list
enum GameKind: String, CaseIterable, Identifiable {
    case battleship = "Battleship"
    case ticTacToe = "Tic-Tac-Toe"
    case rps = "Rock Paper Scissors"
    var id: String { rawValue }
}

// 🕹️ the games window
struct GamesView: View {
    @ObservedObject var brain: PetBrain
    @State private var game: GameKind = .battleship

    var body: some View {
        let theme = Theme.of(brain.critter)            // follows current pet
        let mark = brain.critter.emoji

        ZStack {
            GamesBackground(theme: theme)

            VStack(spacing: 18) {
                // tabs
                Picker("", selection: $game) {
                    ForEach(GameKind.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 400)

                // current game
                Group {
                    switch game {
                    case .battleship: BattleshipView(theme: theme, petMark: mark)
                    case .ticTacToe: TicTacToeView(theme: theme, petMark: mark)
                    case .rps: RPSView(theme: theme, petMark: mark)
                    }
                }
                .frame(maxHeight: .infinity)
            }
            .padding(.top, 36)                         // clear the title bar
            .padding([.horizontal, .bottom], 20)
        }
        .foregroundStyle(theme.text)
        .environment(\.colorScheme, theme.dark ? .dark : .light)  // tabs stay readable
        .frame(minWidth: 560, minHeight: 560)
        .animation(.easeInOut(duration: 0.4), value: brain.critter)
    }
}
