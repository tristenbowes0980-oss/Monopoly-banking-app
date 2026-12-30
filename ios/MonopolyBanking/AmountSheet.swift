import SwiftUI

/// Amount entry for Buy / Pay Player / Collect / Pay Bank.
/// The current player is already known, so this never asks
/// anyone to scan or re-identify a card.
struct AmountSheet: View {
    @EnvironmentObject private var store: GameStore
    @Environment(\.dismiss) private var dismiss

    let action: MoneyAction

    @State private var amountText: String = ""
    @State private var recipientID: UUID?

    private var amount: Int { Int(amountText) ?? 0 }
    private var quickAmounts = [10, 20, 50, 100, 200, 500]

    private var otherPlayers: [Player] {
        store.players.filter { $0.id != store.currentPlayer?.id }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.cream.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 16) {
                        if let current = store.currentPlayer {
                            Text("\(current.token) \(current.name)  •  \(current.balance.moneyText)")
                                .font(.headline)
                                .foregroundColor(Theme.ink)
                        }

                        Text(amount == 0 ? "$0" : amount.moneyText)
                            .font(.system(size: 52, weight: .black, design: .rounded))
                            .foregroundColor(Theme.deepGreen)

                        if action == .payPlayer {
                            recipientPicker
                        }

                        quickAmountRow
                        keypad
                        confirmButton
                    }
                    .padding(16)
                }
            }
            .navigationTitle(action.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .onAppear {
            if recipientID == nil {
                recipientID = otherPlayers.first?.id
            }
        }
    }

    // MARK: - Pieces

    private var recipientPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Pay to")
                .font(.headline)
                .foregroundColor(Theme.ink)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(otherPlayers) { player in
                    Button {
                        recipientID = player.id
                    } label: {
                        Text("\(player.token) \(player.name)")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(recipientID == player.id ? player.color.color : Color.white)
                            .foregroundColor(recipientID == player.id ? .white : Theme.ink)
                            .cornerRadius(14)
                    }
                }
            }
        }
    }

    private var quickAmountRow: some View {
        HStack(spacing: 8) {
            ForEach(quickAmounts, id: \.self) { value in
                Button {
                    amountText = "\(value)"
                } label: {
                    Text("$\(value)")
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(amount == value ? Theme.gold : Color.white)
                        .foregroundColor(Theme.ink)
                        .cornerRadius(10)
                }
            }
        }
    }

    private var keypad: some View {
        let rows: [[String]] = [
            ["1", "2", "3"],
            ["4", "5", "6"],
            ["7", "8", "9"],
            ["00", "0", "⌫"]
        ]
        return VStack(spacing: 10) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 10) {
                    ForEach(row, id: \.self) { key in
                        Button {
                            tapKey(key)
                        } label: {
                            Text(key)
                                .font(.title2.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(Color.white)
                                .foregroundColor(Theme.ink)
                                .cornerRadius(14)
                        }
                    }
                }
            }
        }
    }

    private var confirmButton: some View {
        Button {
            confirm()
        } label: {
            Text(confirmTitle)
                .font(.title3.weight(.black))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .background(amount > 0 ? Theme.boardGreen : Color.gray)
                .foregroundColor(.white)
                .cornerRadius(16)
        }
        .disabled(amount <= 0 || (action == .payPlayer && recipientID == nil))
        .padding(.bottom, 12)
    }

    private var confirmTitle: String {
        guard amount > 0, let current = store.currentPlayer else { return action.title }
        switch action {
        case .buy:
            return "Buy for \(amount.moneyText)  →  \((current.balance - amount).moneyText)"
        case .payBank:
            return "Pay \(amount.moneyText)  →  \((current.balance - amount).moneyText)"
        case .collect:
            return "Collect \(amount.moneyText)  →  \((current.balance + amount).moneyText)"
        case .payPlayer:
            let name = otherPlayers.first(where: { $0.id == recipientID })?.name ?? "player"
            return "Pay \(name) \(amount.moneyText)"
        }
    }

    // MARK: - Logic

    private func tapKey(_ key: String) {
        if key == "⌫" {
            if !amountText.isEmpty { amountText.removeLast() }
        } else if amountText.count < 7 {
            amountText = amountText == "0" ? key : amountText + key
        }
    }

    private func confirm() {
        guard amount > 0 else { return }
        switch action {
        case .buy:
            store.buy(amount: amount)
        case .payBank:
            store.payBank(amount: amount)
        case .collect:
            store.collectFromBank(amount: amount)
        case .payPlayer:
            if let recipientID {
                store.payPlayer(recipientID: recipientID, amount: amount)
            }
        }
        dismiss()
    }
}
