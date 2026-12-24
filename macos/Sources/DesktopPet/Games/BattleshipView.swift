import SwiftUI

// 🚢 one player's board
struct Fleet {
    static let n = 8                       // 8×8 grid
    static let lengths = [4, 3, 3, 2]      // ship sizes

    var ships: [[Int]] = []                // each ship = its cell indexes
    var shots = Set<Int>()                 // cells fired at

    // place ships randomly, no overlap
    static func random() -> Fleet {
        var f = Fleet()
        var taken = Set<Int>()
        for len in lengths {
            while true {
                let across = Bool.random()
                let r = Int.random(in: 0..<(across ? n : n - len + 1))
                let c = Int.random(in: 0..<(across ? n - len + 1 : n))
                let cells = (0..<len).map { across ? r * n + c + $0 : (r + $0) * n + c }
                if taken.isDisjoint(with: cells) {
                    f.ships.append(cells)
                    taken.formUnion(cells)
                    break
                }
            }
        }
        return f
    }

    func ship(at i: Int) -> Int? { ships.firstIndex { $0.contains(i) } }
    func isSunk(_ s: Int) -> Bool { ships[s].allSatisfy(shots.contains) }
    var allSunk: Bool { ships.indices.allSatisfy(isSunk) }

    // up/down/left/right cells
    static func neighbors(_ i: Int) -> [Int] {
        let r = i / n, c = i % n
        var out: [Int] = []
        if r > 0 { out.append(i - n) }
        if r < n - 1 { out.append(i + n) }
        if c > 0 { out.append(i - 1) }
        if c < n - 1 { out.append(i + 1) }
        return out
    }
}

// 🌊 battleship vs pet
struct BattleshipView: View {
    let theme: Theme
    let petMark: String

    @State private var mine = Fleet.random()     // your ships (pet shoots here)
    @State private var theirs = Fleet.random()   // pet's ships (you shoot here)
    @State private var status = "fire at the pet's board →"
    @State private var busy = false              // pet's turn
    @State private var over = false
    @State private var you = 0
    @State private var them = 0

    var body: some View {
        VStack(spacing: 14) {
            ScoreRow(you: you, them: them, petMark: petMark)
            Text(status).font(.system(.title3, design: .rounded).weight(.semibold))

            HStack(alignment: .top, spacing: 22) {
                grid("your fleet", mine, enemy: false)
                grid("\(petMark) fleet", theirs, enemy: true)
            }

            Button("new game", action: reset).buttonStyle(PlayButton(theme: theme))
        }
    }

    // 🔲 one 8×8 board
    private func grid(_ title: String, _ fleet: Fleet, enemy: Bool) -> some View {
        VStack(spacing: 6) {
            Text(title).font(.system(size: 13, weight: .semibold, design: .rounded)).opacity(0.8)
            VStack(spacing: 3) {
                ForEach(0..<Fleet.n, id: \.self) { r in
                    HStack(spacing: 3) {
                        ForEach(0..<Fleet.n, id: \.self) { c in
                            cell(r * Fleet.n + c, fleet, enemy: enemy)
                        }
                    }
                }
            }
            .padding(7)
            .background(RoundedRectangle(cornerRadius: 12).fill(theme.card))
        }
    }

    // ▫️ one cell
    private func cell(_ i: Int, _ fleet: Fleet, enemy: Bool) -> some View {
        let shot = fleet.shots.contains(i)
        let s = fleet.ship(at: i)
        let sunk = s.map(fleet.isSunk) ?? false
        let showShip = s != nil && (!enemy || sunk || over)   // hide pet's ships

        return ZStack {
            RoundedRectangle(cornerRadius: 5)
                .fill(showShip ? theme.ship.opacity(sunk ? 0.55 : 1) : theme.cell)
            if shot && s != nil {
                Circle().fill(theme.hit).padding(4).transition(.scale)       // 💥 hit
            } else if shot {
                Circle().fill(theme.miss).padding(8).transition(.scale)      // miss
            }
        }
        .frame(width: 24, height: 24)
        .contentShape(Rectangle())
        .onTapGesture { if enemy { fire(i) } }
    }

    // 🎯 your shot
    private func fire(_ i: Int) {
        guard !busy, !over, !theirs.shots.contains(i) else { return }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { _ = theirs.shots.insert(i) }

        if let s = theirs.ship(at: i) {
            status = theirs.isSunk(s) ? "you sank one 💥" : "hit!"
        } else {
            status = "miss"
        }
        if theirs.allSunk { over = true; you += 1; status = "you win 🎉"; return }

        busy = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { petFire() }  // pet "aims"
    }

    // 🐙 pet's shot
    private func petFire() {
        let target = petTarget()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { _ = mine.shots.insert(target) }
        busy = false

        if mine.allSunk { over = true; them += 1; status = "\(petMark) wins"; return }
        if let s = mine.ship(at: target) {
            status = mine.isSunk(s) ? "\(petMark) sank your ship 😬" : "\(petMark) hit you"
        } else {
            status = "\(petMark) missed · your turn"
        }
    }

    // 🧠 pet aim: chase hits, else checkerboard guess
    private func petTarget() -> Int {
        let open = (0..<Fleet.n * Fleet.n).filter { !mine.shots.contains($0) }
        let liveHits = mine.shots.filter { i in
            mine.ship(at: i).map { !mine.isSunk($0) } ?? false     // hit but not sunk
        }
        for h in liveHits.shuffled() {
            if let nb = Fleet.neighbors(h).shuffled().first(where: { !mine.shots.contains($0) }) {
                return nb
            }
        }
        let checker = open.filter { ($0 / Fleet.n + $0 % Fleet.n) % 2 == 0 }
        return checker.randomElement() ?? open.randomElement()!
    }

    private func reset() {
        withAnimation {
            mine = Fleet.random()
            theirs = Fleet.random()
        }
        busy = false
        over = false
        status = "fire at the pet's board →"
    }
}
