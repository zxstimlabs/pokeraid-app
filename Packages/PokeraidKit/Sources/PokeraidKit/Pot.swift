import Foundation

/// The money side of a game played for chips: what each player buys in for, the chips each finishes with, and so what
/// each takes from the pot. Amounts are plain values, the same as the chips, with no currency.
public struct Pot: Codable, Equatable, Sendable {
    /// What a buy-in costs: a new player buys in for it, and so does each rebuy.
    public var buyIn: Int
    public var players: [Player]

    public init(buyIn: Int = 500, players: [Player] = []) {
        self.buyIn = buyIn
        self.players = players
    }

    /// A player in the game, from their buy-ins to their chips at the end.
    public struct Player: Codable, Equatable, Identifiable, Sendable {
        public let id: UUID
        public var name: String
        /// What the player put in each time they bought in: the first buy-in, then each rebuy.
        public var buyIns: [Int]
        /// The chips the player finished with, nil until counted.
        public var chips: Int?
        /// Chips added to the player's count to even it out with the buy-ins, or taken away when below zero.
        public var adjustment: Int

        public init(id: UUID = UUID(), name: String, buyIns: [Int], chips: Int? = nil, adjustment: Int = 0) {
            self.id = id
            self.name = name
            self.buyIns = buyIns
            self.chips = chips
            self.adjustment = adjustment
        }

        /// Everything the player put in.
        public var paidIn: Int {
            buyIns.reduce(0, +)
        }

        /// What the player won by their count alone, or lost when below zero: before evening out. Nil until counted.
        public var won: Int? {
            chips.map { $0 - paidIn }
        }

        /// What the player takes from the pot: their chips, evened out. Nil until counted.
        public var payout: Int? {
            chips.map { $0 + adjustment }
        }

        /// What the player won, or lost when below zero, once evened out. Nil until counted.
        public var net: Int? {
            payout.map { $0 - paidIn }
        }
    }

    /// Adds a player, bought in once.
    public mutating func addPlayer(named name: String) {
        players.append(Player(name: name, buyIns: [buyIn]))
    }

    /// Buys a player in again.
    public mutating func rebuy(_ id: Player.ID) {
        guard let index = players.firstIndex(where: { $0.id == id }) else { return }
        players[index].buyIns.append(buyIn)
    }

    /// Everything the players put in.
    public var paidIn: Int {
        players.reduce(0) { $0 + $1.paidIn }
    }

    /// The chips counted so far, before evening out.
    public var counted: Int {
        players.reduce(0) { $0 + ($1.chips ?? 0) }
    }

    /// Whether every player's chips are counted.
    public var isCounted: Bool {
        !players.isEmpty && players.allSatisfy { $0.chips != nil }
    }

    /// How far the count, evened out, is from the buy-ins: above zero when chips are missing, below zero when there are
    /// extra. The payouts add up to what was paid in once it's zero. Nil until every player's chips are counted.
    public var missingChips: Int? {
        guard isCounted else { return nil }
        return paidIn - players.reduce(0) { $0 + ($1.payout ?? 0) }
    }

    /// Evens out the count by splitting what's missing (or extra) among the players who won, by how much each won, so the
    /// big winners take most of it. Replaces any evening out so far. Does nothing until every player's chips are
    /// counted, or if nobody won.
    public mutating func splitAmongWinners() {
        guard isCounted else { return }
        let missing = paidIn - counted
        let winnings = players.map { max($0.won ?? 0, 0) }
        let won = winnings.reduce(0, +)
        guard won > 0 else { return }
        // Each winner's share rounded down, then the chips that rounding left over, one each to the largest remainders.
        var shares = winnings.map { abs(missing) * $0 / won }
        let remainders = winnings.map { abs(missing) * $0 % won }
        let leftOver = abs(missing) - shares.reduce(0, +)
        let largest = players.indices.sorted { (remainders[$0], winnings[$0]) > (remainders[$1], winnings[$1]) }
        for index in largest.prefix(leftOver) {
            shares[index] += 1
        }
        for index in players.indices {
            players[index].adjustment = missing.signum() * shares[index]
        }
    }

    /// One player paying another to settle up.
    public struct Payment: Hashable, Sendable {
        public let from: Player.ID
        public let to: Player.ID
        public let amount: Int

        public init(from: Player.ID, to: Player.ID, amount: Int) {
            self.from = from
            self.to = to
            self.amount = amount
        }
    }

    /// Who pays whom to settle up when the money isn't in the pot: the players who lost pay the ones who won, the
    /// biggest loser to the biggest winner first. At most one payment fewer than the players. Nil until the count is
    /// even.
    public var payments: [Payment]? {
        guard missingChips == 0 else { return nil }
        // What each owes or is owed, biggest first.
        var owes = players.compactMap { player in player.net.flatMap { $0 < 0 ? (player.id, -$0) : nil } }
            .sorted { $0.1 > $1.1 }
        var owed = players.compactMap { player in player.net.flatMap { $0 > 0 ? (player.id, $0) : nil } }
            .sorted { $0.1 > $1.1 }
        var payments: [Payment] = []
        var (loser, winner) = (0, 0)
        while loser < owes.count, winner < owed.count {
            let amount = min(owes[loser].1, owed[winner].1)
            payments.append(Payment(from: owes[loser].0, to: owed[winner].0, amount: amount))
            owes[loser].1 -= amount
            owed[winner].1 -= amount
            if owes[loser].1 == 0 { loser += 1 }
            if owed[winner].1 == 0 { winner += 1 }
        }
        return payments
    }

    /// A new game for the same buy-in: the same players bought in once each, or none.
    public func newGame(keepingPlayers: Bool) -> Pot {
        Pot(buyIn: buyIn, players: keepingPlayers ? players.map { Player(name: $0.name, buyIns: [buyIn]) } : [])
    }
}
