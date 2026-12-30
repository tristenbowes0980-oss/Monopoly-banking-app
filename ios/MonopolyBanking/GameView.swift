import SwiftUI
import PhotosUI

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
    @State private var showingTradeSell = false
    @State private var pickingPhoto = false
    @State private var photoItem: PhotosPickerItem?

    var body: some View {
        NavigationStack {
            ZStack {
                PatternBackground()
                ScrollView {
                    VStack(spacing: 18) {
                        topBar
                        BannerView(text: "ROLL, MOVE, SCAN")
                        if let current = store.currentPlayer {
                            BalancePill(player: current,
                                        propertyCount: store.propertyCount(for: current.id))
                            bigAvatar(current)
                            Text("\(current.token) \(current.name)'s turn")
                                .font(.roundedBlack(28))
                                .foregroundColor(.white)
                                .shadow(color: Color.black.opacity(0.3), radius: 4, y: 2)
                        }
                        BlueGlossyButton(title: "SCAN",
                                         systemName: "qrcode.viewfinder",
                                         fontSize: 34) {
                            scanningProperty = true
                        }
                        WhiteGlossyButton(title: "TRADE & SELL",
                                          systemName: "arrow.left.arrow.right",
                                          fontSize: 24) {
                            showingTradeSell = true
                        }
                        actionGrid
                        passGOAndEndTurn
                        balances
                        bottomRow
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                }
            }
            .navigationBarHidden(true)
        }
        .sheet(item: $activeAction) { action in
            AmountSheet(action: action)
                .environmentObject(store)
        }
        .sheet(isPresented: $scanningProperty) {
            CardScannerView(player: store.currentPlayer,
                            propertyCount: store.currentPlayer.map {
                                store.propertyCount(for: $0.id)
                            } ?? 0) { code in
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
        .sheet(isPresented: $showingTradeSell) {
            TradeSellSheet()
                .environmentObject(store)
        }
        .sheet(isPresented: $showingHistory) {
            HistoryView()
                .environmentObject(store)
        }
        .photosPicker(isPresented: $pickingPhoto, selection: $photoItem, matching: .images)
        .onChange(of: photoItem) { _, newItem in
            guard let newItem, let playerID = store.currentPlayer?.id else { return }
            Task {
                let loaded = try? await newItem.loadTransferable(type: Data.self)
                if let data = loaded ?? nil,
                   let jpeg = PhotoHelper.downscaledJPEG(from: data) {
                    await MainActor.run {
                        store.setPhoto(playerID: playerID, photoData: jpeg)
                    }
                }
            }
        }
        .confirmationDialog("Start a new game?", isPresented: $confirmingNewGame, titleVisibility: .visible) {
            Button("New Game", role: .destructive) { store.newGame() }
            Button("Cancel", role: .cancel) {}
        }
    }

    // MARK: - Pieces

    private var topBar: some View {
        HStack {
            Spacer()
            Menu {
                Button {
                    showingHistory = true
                } label: {
                    Label("History", systemImage: "list.bullet")
                }
                Button {
                    store.undoLast()
                } label: {
                    Label("Undo Last", systemImage: "arrow.uturn.backward")
                }
                .disabled(store.transactions.isEmpty)
                Button(role: .destructive) {
                    confirmingNewGame = true
                } label: {
                    Label("New Game", systemImage: "arrow.counterclockwise")
                }
            } label: {
                CircleIconLabel(systemName: "gearshape.fill")
            }
        }
    }

    /// Huge circular player photo; tap it to pick a new photo.
    private func bigAvatar(_ player: Player) -> some View {
        Button {
            pickingPhoto = true
        } label: {
            PlayerAvatar(player: player, size: 230, ringWidth: 10)
                .overlay(alignment: .bottomTrailing) {
                    CircleIconLabel(systemName: "camera.fill", size: 52)
                        .offset(x: -6, y: -6)
                }
        }
        .buttonStyle(.plain)
    }

    private var actionGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            ForEach([MoneyAction.buy, .payPlayer, .collect, .payBank]) { action in
                WhiteGlossyButton(title: action.title,
                                  systemName: action.systemImage,
                                  fontSize: 19) {
                    activeAction = action
                }
            }
        }
    }

    private var passGOAndEndTurn: some View {
        HStack(spacing: 12) {
            WhiteGlossyButton(title: "PASS GO +M200",
                              systemName: "arrow.right.circle.fill",
                              fontSize: 19) {
                store.passGO()
            }
            BlueGlossyButton(title: "END TURN",
                             systemName: "forward.fill",
                             fontSize: 19) {
                store.endTurn()
            }
        }
    }

    private var balances: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("PLAYERS")
                .font(.roundedBlack(18))
                .foregroundColor(.white)
                .shadow(color: Color.black.opacity(0.3), radius: 3, y: 2)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach(store.players) { player in
                    let isCurrent = player.id == store.currentPlayer?.id
                    HStack(spacing: 10) {
                        PlayerAvatar(player: player, size: 46, ringWidth: 3)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(player.name)
                                .font(.system(size: 16, weight: .heavy, design: .rounded))
                                .foregroundColor(Theme.ink)
                                .lineLimit(1)
                            HStack(spacing: 6) {
                                Text(player.balance.moneyText)
                                    .font(.roundedBlack(17))
                                    .foregroundColor(player.balance < 0 ? .red : Theme.bgGreenDark)
                                Image(systemName: "house.fill")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(Theme.bgGreenDark)
                                Text("\(store.propertyCount(for: player.id))")
                                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                                    .foregroundColor(Theme.ink)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(10)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(isCurrent ? Theme.gold : Color.clear, lineWidth: 4)
                    )
                    .shadow(color: Color.black.opacity(0.18), radius: 5, y: 3)
                    .scaleEffect(isCurrent ? 1.03 : 1.0)
                }
            }
        }
    }

    private var bottomRow: some View {
        HStack(spacing: 12) {
            bottomButton(title: "Undo", systemName: "arrow.uturn.backward") {
                store.undoLast()
            }
            .disabled(store.transactions.isEmpty)
            .opacity(store.transactions.isEmpty ? 0.45 : 1)

            bottomButton(title: "History", systemName: "list.bullet") {
                showingHistory = true
            }

            bottomButton(title: "New Game", systemName: "arrow.counterclockwise") {
                confirmingNewGame = true
            }
        }
        .padding(.bottom, 24)
    }

    private func bottomButton(title: String, systemName: String,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemName)
                .font(.system(size: 16, weight: .heavy, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Color.white)
                .foregroundColor(Theme.ink)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .shadow(color: Color.black.opacity(0.18), radius: 5, y: 3)
        }
        .buttonStyle(.plain)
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
                PatternBackground()
                ScrollView {
                    VStack(spacing: 16) {
                        BannerView(text: "SCAN CARD", fontSize: 22)
                        if let current = store.currentPlayer {
                            BalancePill(player: current,
                                        propertyCount: store.propertyCount(for: current.id))
                        }
                        card
                        Spacer(minLength: 0)
                    }
                    .padding(20)
                }
            }
            .navigationTitle(store.propertyName(for: code) ?? "Property Card")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundColor(.white)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var card: some View {
        VStack(spacing: 16) {
            if let owner = store.owner(ofProperty: code) {
                ownedView(owner: owner)
            } else if store.players.contains(where: { $0.cardCode == code }) {
                Text("That's a player card, not a property.")
                    .font(.system(size: 17, weight: .heavy, design: .rounded))
                    .foregroundColor(Theme.ink)
                    .multilineTextAlignment(.center)
            } else {
                buyView
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: Color.black.opacity(0.22), radius: 8, y: 4)
    }

    private var buyView: some View {
        VStack(spacing: 16) {
            Text("Nobody owns this yet.")
                .font(.system(size: 18, weight: .heavy, design: .rounded))
                .foregroundColor(Theme.ink)
            TextField("Property name (like Boardwalk)", text: $name)
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .padding(12)
                .background(Color(red: 0.94, green: 0.96, blue: 0.94))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            amountField(placeholder: "Price")
            quickAmounts
            BlueGlossyButton(title: "Buy for \(amount.moneyText)", fontSize: 21) {
                store.buyProperty(code: code, name: name, price: amount)
                dismiss()
            }
            .disabled(amount <= 0)
            .opacity(amount > 0 ? 1 : 0.5)
        }
    }

    private func ownedView(owner: Player) -> some View {
        VStack(spacing: 16) {
            PlayerAvatar(player: owner, size: 72, ringWidth: 5)
            Text("\(owner.token) \(owner.name) owns this.")
                .font(.roundedBlack(20))
                .foregroundColor(Theme.ink)
            if owner.id == store.currentPlayer?.id {
                Text("It's yours. Nothing to pay.")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundColor(.secondary)
            } else {
                amountField(placeholder: "Rent amount")
                quickAmounts
                BlueGlossyButton(title: "Pay \(owner.name) \(amount.moneyText) rent",
                                 fontSize: 21) {
                    store.payRent(code: code, amount: amount)
                    dismiss()
                }
                .disabled(amount <= 0)
                .opacity(amount > 0 ? 1 : 0.5)
            }
            Button("Give back to bank", role: .destructive) {
                store.releaseProperty(code: code)
                dismiss()
            }
            .font(.system(size: 16, weight: .heavy, design: .rounded))
        }
    }

    private func amountField(placeholder: String) -> some View {
        HStack(spacing: 6) {
            Text("M")
                .font(.roundedBlack(20))
                .foregroundColor(Theme.bgGreenDark)
            TextField(placeholder, text: $amountText)
                .keyboardType(.numberPad)
                .font(.roundedBlack(20))
                .foregroundColor(Theme.ink)
        }
        .padding(12)
        .background(Color(red: 0.94, green: 0.96, blue: 0.94))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var quickAmounts: some View {
        HStack(spacing: 8) {
            ForEach([50, 100, 200, 300, 400], id: \.self) { value in
                Button(value.moneyText) { amountText = "\(value)" }
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity)
                    .background(amount == value ? Theme.gold : Color(red: 0.94, green: 0.96, blue: 0.94))
                    .foregroundColor(Theme.ink)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
    }
}

/// Trade & Sell: the current player picks one of their properties,
/// then sells it to the bank or trades it to another player for
/// an agreed amount.
struct TradeSellSheet: View {
    @EnvironmentObject private var store: GameStore
    @Environment(\.dismiss) private var dismiss

    private enum Mode: String, CaseIterable, Identifiable {
        case sell = "Sell to Bank"
        case trade = "Trade to Player"
        var id: String { rawValue }
    }

    @State private var mode: Mode = .sell
    @State private var selectedCode: String?
    @State private var amountText = ""
    @State private var recipientID: UUID?

    private var amount: Int { Int(amountText) ?? 0 }

    private var properties: [OwnedProperty] {
        guard let current = store.currentPlayer else { return [] }
        return store.propertiesOwned(by: current.id)
    }

    private var otherPlayers: [Player] {
        store.players.filter { $0.id != store.currentPlayer?.id }
    }

    private var selectedProperty: OwnedProperty? {
        properties.first { $0.code == selectedCode }
    }

    private var canConfirm: Bool {
        guard selectedProperty != nil, !amountText.isEmpty else { return false }
        if mode == .trade && recipientID == nil { return false }
        return true
    }

    var body: some View {
        NavigationStack {
            ZStack {
                PatternBackground()
                ScrollView {
                    VStack(spacing: 16) {
                        BannerView(text: "TRADE & SELL", fontSize: 22)
                        if let current = store.currentPlayer {
                            BalancePill(player: current,
                                        propertyCount: store.propertyCount(for: current.id))
                        }
                        if properties.isEmpty {
                            emptyCard
                        } else {
                            propertyList
                            dealCard
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(20)
                }
            }
            .navigationTitle("Trade & Sell")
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
            if selectedCode == nil {
                selectedCode = properties.first?.code
            }
            if recipientID == nil {
                recipientID = otherPlayers.first?.id
            }
        }
    }

    private var emptyCard: some View {
        VStack(spacing: 10) {
            Image(systemName: "house.fill")
                .font(.system(size: 40))
                .foregroundColor(Theme.bgGreenDark)
            Text("No properties yet.")
                .font(.roundedBlack(20))
                .foregroundColor(Theme.ink)
            Text("Scan a property card to buy one first.")
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: Color.black.opacity(0.22), radius: 8, y: 4)
    }

    private var propertyList: some View {
        VStack(spacing: 10) {
            ForEach(properties) { property in
                Button {
                    selectedCode = property.code
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "house.fill")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(Theme.bgGreenDark)
                        Text(property.name)
                            .font(.system(size: 18, weight: .heavy, design: .rounded))
                            .foregroundColor(Theme.ink)
                            .lineLimit(1)
                        Spacer()
                        if selectedCode == property.code {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 24))
                                .foregroundColor(Theme.buttonBlue)
                        }
                    }
                    .padding(16)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(selectedCode == property.code ? Theme.buttonBlue : Color.clear,
                                    lineWidth: 4)
                    )
                    .shadow(color: Color.black.opacity(0.18), radius: 5, y: 3)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var dealCard: some View {
        VStack(spacing: 16) {
            Picker("Deal", selection: $mode) {
                ForEach(Mode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            if mode == .trade {
                recipientPicker
            }

            HStack(spacing: 6) {
                Text("M")
                    .font(.roundedBlack(20))
                    .foregroundColor(Theme.bgGreenDark)
                TextField(mode == .sell ? "Sell price" : "They pay you", text: $amountText)
                    .keyboardType(.numberPad)
                    .font(.roundedBlack(20))
                    .foregroundColor(Theme.ink)
            }
            .padding(12)
            .background(Color(red: 0.94, green: 0.96, blue: 0.94))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            HStack(spacing: 8) {
                ForEach([50, 100, 200, 300, 400], id: \.self) { value in
                    Button(value.moneyText) { amountText = "\(value)" }
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity)
                        .background(amount == value && !amountText.isEmpty
                                    ? Theme.gold
                                    : Color(red: 0.94, green: 0.96, blue: 0.94))
                        .foregroundColor(Theme.ink)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }

            BlueGlossyButton(title: confirmTitle, fontSize: 21) {
                confirm()
            }
            .disabled(!canConfirm)
            .opacity(canConfirm ? 1 : 0.5)
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: Color.black.opacity(0.22), radius: 8, y: 4)
    }

    private var recipientPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Trade to")
                .font(.system(size: 16, weight: .heavy, design: .rounded))
                .foregroundColor(Theme.ink)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(otherPlayers) { player in
                    Button {
                        recipientID = player.id
                    } label: {
                        HStack(spacing: 8) {
                            PlayerAvatar(player: player, size: 36, ringWidth: 3)
                            Text(player.name)
                                .font(.system(size: 16, weight: .heavy, design: .rounded))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .padding(.horizontal, 8)
                        .background(recipientID == player.id
                                    ? player.color.color
                                    : Color(red: 0.94, green: 0.96, blue: 0.94))
                        .foregroundColor(recipientID == player.id ? .white : Theme.ink)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var confirmTitle: String {
        let name = selectedProperty?.name ?? "property"
        switch mode {
        case .sell:
            return "Sell \(name) for \(amount.moneyText)"
        case .trade:
            let who = otherPlayers.first { $0.id == recipientID }?.name ?? "player"
            return "Trade \(name) to \(who) for \(amount.moneyText)"
        }
    }

    private func confirm() {
        guard let property = selectedProperty, canConfirm else { return }
        switch mode {
        case .sell:
            store.sellPropertyToBank(code: property.code, amount: amount)
        case .trade:
            if let recipientID {
                store.tradeProperty(code: property.code, to: recipientID, amount: amount)
            }
        }
        dismiss()
    }
}
