import Foundation
import Testing
import PokeraidKit

/// A game of five: ten buy-ins of 500, then a count that's 20 chips short of the 5,000 paid in.
private func game() -> Pot {
    var pot = Pot(buyIn: 500)
    for name in ["N", "P", "L", "D", "H"] {
        pot.addPlayer(named: name)
    }
    for name in ["L", "L", "L", "N", "P"] {
        pot.rebuy(pot[name].id)
    }
    for (name, chips) in [("D", 320), ("P", 190), ("N", 1450), ("L", 760), ("H", 2260)] {
        pot[name].chips = chips
    }
    return pot
}

private extension Pot {
    subscript(name: String) -> Player {
        get { players.first { $0.name == name }! }
        set { players[players.firstIndex { $0.name == name }!] = newValue }
    }
}

@Test func playersBuyInAndRebuy() {
    let pot = game()
    #expect(pot.players.map(\.name) == ["N", "P", "L", "D", "H"])
    #expect(pot.players.map(\.paidIn) == [1000, 1000, 2000, 500, 500])
    #expect(pot.paidIn == 5000)
}

@Test func missingChipsOnceEveryoneIsCounted() {
    var pot = game()
    pot["H"].chips = nil
    #expect(!pot.isCounted)
    #expect(pot.missingChips == nil)
    pot["H"].chips = 2260
    #expect(pot.counted == 4980)
    #expect(pot.missingChips == 20)
}

@Test func wonAndLostByTheCount() {
    let pot = game()
    #expect(pot.players.map(\.won) == [450, -810, -1240, -180, 1760])
    #expect(pot.players.map(\.net) == [450, -810, -1240, -180, 1760])
}

@Test func anyPlayerCanEvenOutTheCount() {
    var pot = game()
    pot["H"].adjustment = 15
    #expect(pot.missingChips == 5)
    pot["P"].adjustment = 5
    #expect(pot.missingChips == 0)
    #expect(pot["H"].payout == 2275)
    #expect(pot["H"].net == 1775)
    #expect(pot["P"].net == -805)
}

@Test func missingChipsSplitAmongWinnersByWhatTheyWon() {
    var pot = game()
    pot["L"].adjustment = 100
    pot.splitAmongWinners()
    // 20 by 1,760 to 450: 15.9 and 4.1, so H gets the chip that rounding leaves over.
    #expect(pot.players.map(\.adjustment) == [4, 0, 0, 0, 16])
    #expect(pot.missingChips == 0)
    #expect(pot.players.compactMap(\.payout).reduce(0, +) == pot.paidIn)
    #expect(pot.players.compactMap(\.net).reduce(0, +) == 0)
}

@Test func extraChipsSplitAmongWinnersToo() {
    var pot = game()
    pot["H"].chips = 2310
    #expect(pot.missingChips == -30)
    pot.splitAmongWinners()
    #expect(pot.players.map(\.adjustment) == [-6, 0, 0, 0, -24])
    #expect(pot.missingChips == 0)
}

@Test func splittingWaitsForEveryCountAndAWinner() {
    var pot = game()
    pot["H"].chips = nil
    pot.splitAmongWinners()
    #expect(pot.players.allSatisfy { $0.adjustment == 0 })

    pot = Pot(players: [Pot.Player(name: "A", buyIns: [500], chips: 480)])
    pot.splitAmongWinners()
    #expect(pot.players[0].adjustment == 0)
    #expect(pot.missingChips == 20)
}

@Test func losersPayWinnersOnceEven() throws {
    var pot = game()
    #expect(pot.payments == nil, "Not until the count is even")
    pot.splitAmongWinners()
    // H +1,776 and N +454, from L −1,240, P −810 and D −180.
    let payments = try #require(pot.payments)
    let names = Dictionary(uniqueKeysWithValues: pot.players.map { ($0.id, $0.name) })
    #expect(payments.map { "\(names[$0.from]!) \(names[$0.to]!) \($0.amount)" } == ["L H 1240", "P H 536", "P N 274", "D N 180"])
    for player in pot.players {
        let paid = payments.filter { $0.from == player.id }.reduce(0) { $0 + $1.amount }
        let received = payments.filter { $0.to == player.id }.reduce(0) { $0 + $1.amount }
        #expect(received - paid == player.net, "\(player.name) settles up")
    }
}

@Test func nobodyPaysWhenNobodyWon() {
    let pot = Pot(players: [Pot.Player(name: "A", buyIns: [500], chips: 500), Pot.Player(name: "B", buyIns: [500], chips: 500)])
    #expect(pot.payments == [])
}

@Test func newGameKeepsTheBuyInAndMaybeThePlayers() {
    let pot = game()
    let same = pot.newGame(keepingPlayers: true)
    #expect(same.buyIn == 500)
    #expect(same.players.map(\.name) == ["N", "P", "L", "D", "H"])
    #expect(same.players.allSatisfy { $0.buyIns == [500] && $0.chips == nil && $0.adjustment == 0 })
    #expect(pot.newGame(keepingPlayers: false).players.isEmpty)
}

@Test func potSurvivesSaving() throws {
    var pot = game()
    pot["H"].adjustment = 20
    let saved = try JSONEncoder().encode(pot)
    #expect(try JSONDecoder().decode(Pot.self, from: saved) == pot)
}
