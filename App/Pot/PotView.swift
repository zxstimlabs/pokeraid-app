import PokeraidKit
import SwiftUI

/// The Pot tab: the money side of a game played for chips. Players buy in and buy in again, their chips are counted at
/// the end, and Payout shows what each takes from the pot and won or lost. Friendly games lose or find a few chips, so
/// when the count doesn't match the buy-ins, Even Out adds chips to players or takes them away until it does. The game
/// is kept between launches, as it can outlast the app.
struct PotView: View {
    @State private var pot = Pot.saved
    @State private var addsPlayer = false
    @State private var newName = ""
    @State private var confirmsNewGame = false
    @FocusState private var focus: Field?

    var body: some View {
        List {
            Section {
                LabeledContent("Buy-in") {
                    TextField("Buy-in", value: $pot.buyIn, format: .chips)
                        .chipsField()
                        .focused($focus, equals: .buyIn)
                }
            } footer: {
                Text("What a new player puts in the pot, and each rebuy.")
            }
            buyIns
            if !pot.players.isEmpty {
                chips
            }
            if let missing = pot.missingChips, missing != 0 || pot.players.contains(where: { $0.adjustment != 0 }) {
                evenOut(missing: missing)
            }
            if pot.missingChips == 0 {
                payout
                if let payments = pot.payments, !payments.isEmpty {
                    whoPaysWhom(payments)
                }
            }
        }
        .navigationTitle("Pot")
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("New Game") { confirmsNewGame = true }
                    .disabled(pot.players.isEmpty)
            }
            ToolbarItemGroup(placement: .keyboard) {
                // The number pad has no return key. Not for other keyboards, like the name's in New Player.
                if focus != nil {
                    Spacer()
                    Button("Done") { focus = nil }
                }
            }
        }
        .alert("New Player", isPresented: $addsPlayer) {
            TextField("Name", text: $newName)
            Button("Add") {
                let name = newName.trimmingCharacters(in: .whitespaces)
                pot.addPlayer(named: name.isEmpty ? "Player \(pot.players.count + 1)" : name)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("They buy in for \(pot.buyIn, format: .chips).")
        }
        .confirmationDialog("Start a new game?", isPresented: $confirmsNewGame, titleVisibility: .visible) {
            Button("Same Players") { pot = pot.newGame(keepingPlayers: true) }
            Button("New Players", role: .destructive) { pot = pot.newGame(keepingPlayers: false) }
        } message: {
            Text("Clears this game's buy-ins and chips. The same players start again with one buy-in each.")
        }
        .onChange(of: pot) {
            Pot.saved = pot
        }
    }

    private var buyIns: some View {
        Section {
            ForEach($pot.players) { $player in
                let id = player.id
                NavigationLink {
                    PlayerView(player: $player, buyIn: pot.buyIn) {
                        pot.players.removeAll { $0.id == id }
                    }
                } label: {
                    BuyInRow(player: player) { pot.rebuy(id) }
                }
            }
            .onDelete { pot.players.remove(atOffsets: $0) }
            Button("Add Player", systemImage: "plus") {
                newName = ""
                addsPlayer = true
            }
        } header: {
            SectionHeader("Buy-ins") {
                if !pot.players.isEmpty {
                    Text(pot.paidIn, format: .chips)
                }
            }
        } footer: {
            if !pot.players.isEmpty {
                Text("Tap + when a player buys in again.")
            }
        }
    }

    private var chips: some View {
        Section {
            ForEach($pot.players) { $player in
                LabeledContent(player.name) {
                    TextField("Chips", value: $player.chips, format: .chips, prompt: Text("Count"))
                        .chipsField()
                        .focused($focus, equals: .chips(player.id))
                }
            }
        } header: {
            SectionHeader("Chips at the End") {
                Text("\(pot.counted, format: .chips) of \(pot.paidIn, format: .chips)")
            }
        } footer: {
            if !pot.isCounted {
                Text("Count each player's chips to see the payout.")
            } else if pot.counted < pot.paidIn {
                Text("The count is \(pot.paidIn - pot.counted, format: .chips) short of the buy-ins. Even it out below.")
            } else if pot.counted > pot.paidIn {
                Text("The count is \(pot.counted - pot.paidIn, format: .chips) over the buy-ins. Even it out below.")
            }
        }
    }

    /// Chips added to players or taken away, until the count matches the buy-ins.
    private func evenOut(missing: Int) -> some View {
        Section {
            ForEach($pot.players) { $player in
                LabeledContent {
                    TextField("Adjustment", value: $player.adjustment.zeroAsEmpty, format: .chips.sign(strategy: .always(includingZero: false)), prompt: Text("0"))
                        .chipsField(signed: true)
                        .focused($focus, equals: .adjustment(player.id))
                } label: {
                    Text(player.name)
                    if let won = player.won {
                        Text(won > 0 ? "Won \(won, format: .chips)" : won < 0 ? "Lost \(-won, format: .chips)" : "Even")
                    }
                }
            }
            Button("Split Among Winners", systemImage: "chart.pie") {
                focus = nil
                pot.splitAmongWinners()
            }
            .disabled(!pot.players.contains { ($0.won ?? 0) > 0 })
        } header: {
            SectionHeader("Even Out") {
                if missing > 0 {
                    Text("\(missing, format: .chips) missing")
                } else if missing < 0 {
                    Text("\(-missing, format: .chips) extra")
                } else {
                    Label("Even", systemImage: "checkmark")
                }
            }
        } footer: {
            Text("Add chips to players, or take them away with a minus, until the count matches the buy-ins. Split Among Winners shares the difference by how much each won, so the big winners take most of it.")
        }
    }

    /// What each player takes from the pot, and won or lost, biggest winner first.
    private var payout: some View {
        Section {
            ForEach(pot.players.sorted { ($0.net ?? 0) > ($1.net ?? 0) }) { player in
                LabeledContent {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(player.payout ?? 0, format: .chips)
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(Theme.text)
                        Net(net: player.net ?? 0)
                    }
                } label: {
                    Text(player.name)
                }
            }
        } header: {
            Text("Payout")
        } footer: {
            Text("What each player takes from the pot, and what they won or lost.")
        }
    }

    /// The payments that settle up when the money isn't in the pot.
    private func whoPaysWhom(_ payments: [Pot.Payment]) -> some View {
        let names = Dictionary(uniqueKeysWithValues: pot.players.map { ($0.id, $0.name) })
        return Section {
            ForEach(payments, id: \.self) { payment in
                let (from, to) = (names[payment.from] ?? "", names[payment.to] ?? "")
                LabeledContent {
                    Text(payment.amount, format: .chips)
                        .monospacedDigit()
                        .foregroundStyle(Theme.text)
                } label: {
                    Text("\(from) \(Text(Image(systemName: "arrow.right")).foregroundStyle(.secondary)) \(to)")
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(from) pays \(to) \(payment.amount, format: .chips)")
            }
        } header: {
            Text("Who Pays Whom")
        } footer: {
            Text("If the money isn't in the pot, settle up with these payments instead.")
        }
    }

    /// A text field on the page, for the keyboard's Done button.
    private enum Field: Hashable {
        case buyIn
        case chips(Pot.Player.ID)
        case adjustment(Pot.Player.ID)
    }
}

/// A player in Buy-ins: how many times they bought in and for how much in all, and the + that buys them in again.
private struct BuyInRow: View {
    let player: Pot.Player
    let rebuy: () -> Void

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(player.name)
                // Not inflected: that gives "2 buys-in".
                Text(player.buyIns.count == 1 ? "1 buy-in" : "\(player.buyIns.count) buy-ins")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(player.paidIn, format: .chips)
                .monospacedDigit()
            Button("Rebuy", systemImage: "plus.circle.fill", action: rebuy)
                .labelStyle(.iconOnly)
                .font(.title2)
                // Not the row's link: the + takes its own taps.
                .buttonStyle(.borderless)
                .accessibilityLabel("Rebuy \(player.name)")
        }
    }
}

/// What a player won, with a plus, or lost, with a minus.
private struct Net: View {
    let net: Int

    var body: some View {
        Text(net, format: .chips.sign(strategy: .always(includingZero: false)))
            .font(.subheadline.monospacedDigit())
            .foregroundStyle(net > 0 ? Theme.accent : net < 0 ? Theme.danger : .secondary)
    }
}

/// A section's title with a figure at its end, like a total.
struct SectionHeader<Trailing: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let trailing: Trailing

    init(_ title: LocalizedStringKey, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.trailing = trailing()
    }

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            trailing
                .monospacedDigit()
                // Not the header's capitals, on iOS 18.
                .textCase(nil)
        }
    }
}

extension FormatStyle where Self == IntegerFormatStyle<Int> {
    /// Amounts of chips: whole numbers with commas between thousands. In English (`Locale.english`) for text fields, which
    /// unlike `Text` don't take the locale from the environment.
    static var chips: Self {
        .number.locale(.english)
    }
}

extension View {
    /// A text field for an amount of chips, on a number pad, or with `signed`, a keyboard that has a minus sign.
    func chipsField(signed: Bool = false) -> some View {
        keyboardType(signed ? .numbersAndPunctuation : .numberPad)
            .multilineTextAlignment(.trailing)
            .monospacedDigit()
    }
}

private extension Binding<Int> {
    /// Nil for zero, so a field shows its prompt rather than a 0, and an emptied field is zero.
    var zeroAsEmpty: Binding<Int?> {
        Binding<Int?> {
            wrappedValue == 0 ? nil : wrappedValue
        } set: {
            wrappedValue = $0 ?? 0
        }
    }
}

private extension Pot {
    /// The game as it was left, kept in `UserDefaults` between launches.
    static var saved: Pot {
        get {
            UserDefaults.standard.data(forKey: "pot").flatMap { try? JSONDecoder().decode(Pot.self, from: $0) } ?? Pot()
        }
        set {
            UserDefaults.standard.set(try? JSONEncoder().encode(newValue), forKey: "pot")
        }
    }
}

#Preview {
    NavigationStack {
        PotView()
    }
}
