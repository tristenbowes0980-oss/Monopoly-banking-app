import SwiftUI

private struct DraftPlayer: Identifiable {
    var id = UUID()
    var name: String = ""
    var color: PlayerColor
    var token: String
    var cardCode: String = ""
}

struct SetupView: View {
    @EnvironmentObject private var store: GameStore

    @State private var drafts: [DraftPlayer] = []
    @State private var startingBalanceText: String = "1500"
    @State private var scanningDraftID: UUID?

    private let tokens = ["🚗", "🎩", "🐶", "🚢", "👞", "🐱"]

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.cream.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 16) {
                        header
                        startingMoneyCard
                        ForEach($drafts) { $draft in
                            playerCard(draft: $draft)
                        }
                        if drafts.count < 6 {
                            addPlayerButton
                        }
                        startButton
                    }
                    .padding(16)
                }
            }
            .navigationBarHidden(true)
        }
        .onAppear(perform: loadDraftsIfNeeded)
        .sheet(item: scanningBinding) { wrapper in
            CardScannerView { code in
                if let index = drafts.firstIndex(where: { $0.id == wrapper.id }) {
                    drafts[index].cardCode = code
                }
                scanningDraftID = nil
            }
        }
    }

    // MARK: - Pieces

    private var header: some View {
        VStack(spacing: 4) {
            Text("MONOPOLY")
                .font(.system(size: 38, weight: .black, design: .rounded))
                .foregroundColor(Theme.deepGreen)
            Text("BANKING")
                .font(.system(size: 22, weight: .heavy, design: .rounded))
                .tracking(6)
                .foregroundColor(Theme.boardGreen)
        }
        .padding(.top, 12)
    }

    private var startingMoneyCard: some View {
        HStack {
            Text("Starting money")
                .font(.headline)
                .foregroundColor(Theme.ink)
            Spacer()
            Text("$")
                .font(.title3.bold())
                .foregroundColor(Theme.ink)
            TextField("1500", text: $startingBalanceText)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .font(.title3.bold())
                .frame(width: 110)
                .padding(8)
                .background(Color.white)
                .cornerRadius(10)
        }
        .padding(16)
        .background(Color.white.opacity(0.7))
        .cornerRadius(16)
    }

    private func playerCard(draft: Binding<DraftPlayer>) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Menu {
                    ForEach(tokens, id: \.self) { token in
                        Button(token) { draft.wrappedValue.token = token }
                    }
                } label: {
                    Text(draft.wrappedValue.token)
                        .font(.system(size: 34))
                        .frame(width: 56, height: 56)
                        .background(draft.wrappedValue.color.color.opacity(0.18))
                        .cornerRadius(14)
                }

                TextField("Player name", text: draft.name)
                    .font(.title3.bold())
                    .padding(10)
                    .background(Color.white)
                    .cornerRadius(10)

                if drafts.count > 2 {
                    Button {
                        drafts.removeAll { $0.id == draft.wrappedValue.id }
                    } label: {
                        Image(systemName: "minus.circle.fill")
                            .font(.title2)
                            .foregroundColor(.red)
                    }
                }
            }

            HStack(spacing: 10) {
                ForEach(PlayerColor.allCases) { color in
                    Button {
                        draft.wrappedValue.color = color
                    } label: {
                        Circle()
                            .fill(color.color)
                            .frame(width: 34, height: 34)
                            .overlay(
                                Circle().stroke(
                                    draft.wrappedValue.color == color ? Theme.ink : Color.clear,
                                    lineWidth: 3
                                )
                            )
                    }
                }
                Spacer()
            }

            HStack(spacing: 10) {
                Image(systemName: "creditcard.fill")
                    .foregroundColor(draft.wrappedValue.color.color)
                TextField("Card code", text: draft.cardCode)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.characters)
                    .padding(10)
                    .background(Color.white)
                    .cornerRadius(10)
                Button {
                    scanningDraftID = draft.wrappedValue.id
                } label: {
                    Label("Scan", systemImage: "barcode.viewfinder")
                        .font(.headline)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Theme.boardGreen)
                        .foregroundColor(.white)
                        .cornerRadius(10)
                }
            }
        }
        .padding(16)
        .background(Color.white.opacity(0.7))
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(draft.wrappedValue.color.color, lineWidth: 3)
        )
    }

    private var addPlayerButton: some View {
        Button {
            addDraft()
        } label: {
            Label("Add Player (\(drafts.count)/6)", systemImage: "plus.circle.fill")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Color.white)
                .foregroundColor(Theme.boardGreen)
                .cornerRadius(16)
        }
    }

    private var startButton: some View {
        Button {
            startGame()
        } label: {
            Text("START GAME")
                .font(.title2.weight(.black))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .background(Theme.boardGreen)
                .foregroundColor(.white)
                .cornerRadius(16)
        }
        .padding(.bottom, 24)
    }

    // MARK: - Logic

    private struct ScanTarget: Identifiable { let id: UUID }

    private var scanningBinding: Binding<ScanTarget?> {
        Binding(
            get: { scanningDraftID.map { ScanTarget(id: $0) } },
            set: { scanningDraftID = $0?.id }
        )
    }

    private func loadDraftsIfNeeded() {
        guard drafts.isEmpty else { return }
        if store.players.isEmpty {
            drafts = [
                DraftPlayer(color: .red, token: tokens[0]),
                DraftPlayer(color: .blue, token: tokens[1])
            ]
        } else {
            drafts = store.players.map {
                DraftPlayer(name: $0.name, color: $0.color, token: $0.token, cardCode: $0.cardCode)
            }
            startingBalanceText = "\(store.state.startingBalance)"
        }
    }

    private func addDraft() {
        guard drafts.count < 6 else { return }
        let index = drafts.count
        drafts.append(DraftPlayer(color: PlayerColor.allCases[index % PlayerColor.allCases.count],
                                  token: tokens[index % tokens.count]))
    }

    private func startGame() {
        let starting = Int(startingBalanceText) ?? 1500
        let players = drafts.enumerated().map { index, draft in
            Player(
                name: draft.name.trimmingCharacters(in: .whitespaces).isEmpty
                    ? "Player \(index + 1)"
                    : draft.name.trimmingCharacters(in: .whitespaces),
                color: draft.color,
                token: draft.token,
                balance: starting,
                cardCode: draft.cardCode.trimmingCharacters(in: .whitespaces).isEmpty
                    ? "\(draft.color.displayName.uppercased())-CARD"
                    : draft.cardCode.trimmingCharacters(in: .whitespaces)
            )
        }
        store.startGame(players: players, startingBalance: starting)
    }
}
