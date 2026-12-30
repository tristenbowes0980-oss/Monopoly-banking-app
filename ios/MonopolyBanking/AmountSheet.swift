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
    private let quickAmounts = [10, 20, 50, 100, 200, 500]

    private var otherPlayers: [Player] {
        store.players.filter { $0.id != store.currentPlayer?.id }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                PatternBackground()
                ScrollView {
                    VStack(spacing: 16) {
                        if let current = store.currentPlayer {
                            BalancePill(player: current,
                                        propertyCount: store.propertyCount(for: current.id))
                        }

                        Text(amount.moneyText)
                            .font(.roundedBlack(56))
                            .foregroundColor(.white)
                            .shadow(color: Color.black.opacity(0.3), radius: 4, y: 2)

                        if action == .payPlayer {
                            recipientPicker
                        }

                        quickAmountRow
                        keypad
                        confirmButton
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                }
            }
            .navigationTitle(action.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundColor(.white)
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
                .font(.roundedBlack(17))
                .foregroundColor(.white)
                .shadow(color: Color.black.opacity(0.3), radius: 3, y: 2)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(otherPlayers) { player in
                    Button {
                        recipientID = player.id
                    } label: {
                        HStack(spacing: 8) {
                            PlayerAvatar(player: player, size: 38, ringWidth: 3)
                            Text(player.name)
                                .font(.system(size: 16, weight: .heavy, design: .rounded))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .padding(.horizontal, 8)
                        .background(recipientID == player.id ? player.color.color : Color.white)
                        .foregroundColor(recipientID == player.id ? .white : Theme.ink)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .shadow(color: Color.black.opacity(0.18), radius: 5, y: 3)
                    }
                    .buttonStyle(.plain)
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
                    Text(value.moneyText)
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(amount == value ? Theme.gold : Color.white)
                        .foregroundColor(Theme.ink)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .shadow(color: Color.black.opacity(0.15), radius: 4, y: 2)
                }
                .buttonStyle(.plain)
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
                                .font(.roundedBlack(24))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 15)
                                .background(Color.white)
                                .foregroundColor(Theme.ink)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .shadow(color: Color.black.opacity(0.15), radius: 4, y: 2)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var confirmButton: some View {
        BlueGlossyButton(title: confirmTitle, fontSize: 21) {
            confirm()
        }
        .disabled(amount <= 0 || (action == .payPlayer && recipientID == nil))
        .opacity(amount > 0 ? 1 : 0.5)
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
