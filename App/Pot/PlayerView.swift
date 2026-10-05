import PokeraidKit
import SwiftUI

/// A player's page, opened from their row in Pot › Buy-ins: their name, each time they bought in and for how much, and
/// removing them from the game.
struct PlayerView: View {
    @Binding var player: Pot.Player
    /// What a rebuy costs.
    let buyIn: Int
    /// Removes the player from the game, once their page has gone.
    let remove: () -> Void
    @State private var removes = false
    @FocusState private var focus: Int?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Form {
            Section {
                TextField("Name", text: $player.name)
            }
            Section {
                ForEach(player.buyIns.indices, id: \.self) { index in
                    LabeledContent(index == 0 ? "Buy-in" : "Rebuy \(index)") {
                        TextField("Amount", value: amount(at: index), format: .chips)
                            .chipsField()
                            .focused($focus, equals: index)
                    }
                }
                .onDelete { player.buyIns.remove(atOffsets: $0) }
                Button("Rebuy", systemImage: "plus") {
                    player.buyIns.append(buyIn)
                }
            } header: {
                SectionHeader("Paid In") {
                    Text(player.paidIn, format: .chips)
                }
            } footer: {
                Text("Change an amount, or swipe one away if it was a mistake.")
            }
            Section {
                Button("Remove Player", role: .destructive) {
                    removes = true
                    dismiss()
                }
            }
        }
        .navigationTitle(player.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                // The number pad has no return key. Not for other keyboards, like the name's.
                if focus != nil {
                    Spacer()
                    Button("Done") { focus = nil }
                }
            }
        }
        .onDisappear {
            if removes {
                remove()
            }
        }
    }

    /// One buy-in's amount, safe to read while the field of one just removed is still on screen.
    private func amount(at index: Int) -> Binding<Int> {
        Binding {
            player.buyIns.indices.contains(index) ? player.buyIns[index] : 0
        } set: {
            if player.buyIns.indices.contains(index) {
                player.buyIns[index] = $0
            }
        }
    }
}
