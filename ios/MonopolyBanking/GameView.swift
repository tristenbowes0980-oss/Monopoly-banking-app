import SwiftUI

enum MoneyAction: String, Identifiable {
    case buy, payPlayer, collect, payBank
    var id: String { rawValue }

    var title: String {
        switch self {
        case .buy: return "Buy"
        case .payPlayer: return "Pay Player"
        case .collect: return "Collect"
        case .payBank: return "Pay Bank"
        }
    }

    var systemImage: String {
        switch self {
        case .buy: return "cart.fill"
        case .payPlayer: return "person.2.fill"
        case .collect: return "banknote.fill"
        case .payBank: return "building.columns.fill"
        }
    }
}

struct GameView: View {
    @EnvironmentObject private var store: GameStore

    @State private var activeAction: MoneyAction?
    @State private var showingHistory = false
    @State private var scanningProperty = false
    @State private var scannedPropertyCode: String?
    @State private var confirmingNewGame = false

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.cream.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 16) {
                        if let current = store.currentPlayer {
                            currentPlayerBanner(current)
                        }
                        balances
                        actionGrid
                        scanPropertyButton
                        passGOButton
                        endTurnButton
                        bottomRow
                    }
                    .padding(16)
                }
            }
            .navigationBarHidden(true)
        }
        .sheet(item: $activeAction) { action in
            AmountSheet(action: action)
                .environmentObject(store)
        }
        .sheet(isPresented: $scanningProperty) {
            CardScannerView { code in
                scannedPropertyCode = code
            }
        }
        .sheet(item: Binding(
            get: { scannedPropertyCode.map { ScannedCode(code: $0) } },
            set: { scannedPropertyCode = $0?.code }
        )) { scanned in
            PropertySheet(code: scanned.code)
                .environmentObject(store)
        }
        .sheet(isPresented: $showingHistory) {
            HistoryView()
                .environmentObject(store)
        }
        .confirmationDialog("Start a new game?", isPresented: $confirmingNewGame, titleVisibility: .visible) {
            Button("New Game", role: .destructive) { store.newGame() }
            Button("Cancel", role: .cancel) {}
        }
    }

    // MARK: - Pieces

    private func currentPlayerBanner(_ player: Player) -> some View {
        VStack(spacing: 2) {
            Text("\(player.token) \(player.name)'s turn")
                .font(.system(size: 30, weight: .black, design: .rounded))
                .foregroundColor(.white)
            Text(player.balance.moneyText)
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundColor(player.balance < 0 ? Color(red: 1, green: 0.75, blue: 0.75) : Theme.gold)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .background(player.color.color)
        .cornerRadius(20)
    }

    private var balances: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            ForEach(store.players) { player in
                let isCurrent = player.id == store.currentPlayer?.id
                VStack(spacing: 2) {
                    Text("\(player.token) \(player.name)")
                        .font(.headline)
                        .foregroundColor(Theme.ink)
                        .lineLimit(1)
                    Text(player.balance.moneyText)
                        .font(.title3.weight(.heavy))
                        .foregroundColor(player.balance < 0 ? .red : Theme.deepGreen)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Color.white)
                .cornerRadius(16)
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(player.color.color, lineWidth: isCurrent ? 5 : 2)
                )
                .scaleEffect(isCurrent ? 1.03 : 1.0)
            }
        }
    }

    private var actionGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            ForEach([MoneyAction.buy, .payPlayer, .collect, .payBank]) { action in
                Button {
                    activeAction = action
                } label: {
                    VStack(spacing: 8) {
                        Image(systemName: action.systemImage)
                            .font(.system(size: 28))
                        Text(action.title)
                            .font(.headline)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
                    .background(Theme.boardGreen)
                    .foregroundColor(.white)
                    .cornerRadius(16)
                }
            }
        }
    }

    private var scanPropertyButton: some View {
        Button {
            scanningProperty = true
        } label: {
            Label("Scan Property Card", systemImage: "qrcode.viewfinder")
                .font(.title3.weight(.heavy))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Color.white)
                .foregroundColor(Theme.deepGreen)
                .cornerRadius(16)
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.boardGreen, lineWidth: 3))
        }
    }

    private var passGOButton: some View {
        Button {
            store.passGO()
        } label: {
            Label("Pass GO  +$200", systemImage: "arrow.right.circle.fill")
                .font(.title3.weight(.heavy))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Theme.gold)
                .foregroundColor(Theme.ink)
                .cornerRadius(16)
        }
    }

    private var endTurnButton: some View {
        Button {
            store.endTurn()
        } label: {
            Label("END TURN", systemImage: "forward.fill")
                .font(.title2.weight(.black))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .background(Theme.deepGreen)
                .foregroundColor(.white)
                .cornerRadius(16)
        }
    }

    private var bottomRow: some View {
        HStack(spacing: 12) {
            Button {
                store.undoLast()
            } label: {
                Label("Undo", systemImage: "arrow.uturn.backward")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Color.white)
                    .foregroundColor(Theme.ink)
                    .cornerRadius(14)
            }
            .disabled(store.transactions.isEmpty)
            .opacity(store.transactions.isEmpty ? 0.4 : 1)

            Button {
                showingHistory = true
            } label: {
                Label("History", systemImage: "list.bullet")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Color.white)
                    .foregroundColor(Theme.ink)
                    .cornerRadius(14)
            }

            Button {
                confirmingNewGame = true
            } label: {
                Label("New Game", systemImage: "arrow.counterclockwise")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Color.white)
                    .foregroundColor(.red)
                    .cornerRadius(14)
            }
        }
        .padding(.bottom, 24)
    }
}


private struct ScannedCode: Identifiable {
    let code: String
    var id: String { code }
}

/// Shown after scanning a property card's QR code.
/// Unowned: buy it. Owned by someone else: pay rent. Yours: just says so.
struct PropertySheet: View {
    @EnvironmentObject private var store: GameStore
    @Environment(\.dismiss) private var dismiss
    let code: String

    @State private var name = ""
    @State private var amountText = ""

    private var amount: Int { Int(amountText) ?? 0 }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.cream.ignoresSafeArea()
                VStack(spacing: 16) {
                    if let owner = store.owner(ofProperty: code) {
                        ownedView(owner: owner)
                    } else if store.players.contains(where: { $0.cardCode == code }) {
                        Text("That's a player card, not a property.")
                            .font(.headline)
                            .multilineTextAlignment(.center)
                    } else {
                        buyView
                    }
                    Spacer()
                }
                .padding(20)
            }
            .navigationTitle(store.propertyName(for: code) ?? "Property Card")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var buyView: some View {
        VStack(spacing: 16) {
            Text("Nobody owns this yet.")
                .font(.headline)
            TextField("Property name (like Boardwalk)", text: $name)
                .textFieldStyle(.roundedBorder)
            TextField("Price", text: $amountText)
                .keyboardType(.numberPad)
                .textFieldStyle(.roundedBorder)
            quickAmounts
            Button {
                store.buyProperty(code: code, name: name, price: amount)
                dismiss()
            } label: {
                Text("Buy for \(amount.moneyText)")
                    .font(.title3.weight(.heavy))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(amount > 0 ? Theme.boardGreen : Color.gray)
                    .foregroundColor(.white)
                    .cornerRadius(16)
            }
            .disabled(amount <= 0)
        }
    }

    private func ownedView(owner: Player) -> some View {
        VStack(spacing: 16) {
            Text("\(owner.token) \(owner.name) owns this.")
                .font(.title3.weight(.heavy))
            if owner.id == store.currentPlayer?.id {
                Text("It's yours. Nothing to pay.")
                    .foregroundColor(.secondary)
            } else {
                TextField("Rent amount", text: $amountText)
                    .keyboardType(.numberPad)
                    .textFieldStyle(.roundedBorder)
                quickAmounts
                Button {
                    store.payRent(code: code, amount: amount)
                    dismiss()
                } label: {
                    Text("Pay \(owner.name) \(amount.moneyText) rent")
                        .font(.title3.weight(.heavy))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(amount > 0 ? Theme.boardGreen : Color.gray)
                        .foregroundColor(.white)
                        .cornerRadius(16)
                }
                .disabled(amount <= 0)
            }
            Button("Give back to bank", role: .destructive) {
                store.releaseProperty(code: code)
                dismiss()
            }
        }
    }

    private var quickAmounts: some View {
        HStack(spacing: 8) {
            ForEach([50, 100, 200, 300, 400], id: \.self) { value in
                Button(value.moneyText) { amountText = "\(value)" }
                    .font(.headline)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity)
                    .background(Color.white)
                    .foregroundColor(Theme.deepGreen)
                    .cornerRadius(12)
            }
        }
    }
}
