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
