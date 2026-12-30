import SwiftUI
import PhotosUI
import Combine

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

    /// Back to the title screen (winner DONE, gear menu).
    var onExitToTitle: () -> Void = {}

    @State private var activeAction: MoneyAction?
    @State private var showingHistory = false
    @State private var showingUnlink = false
    @State private var scanningProperty = false
    @State private var scannedPropertyCode: String?
    @State private var confirmingNewGame = false
    @State private var confirmingReset = false
    @State private var showingTradeSell = false
    @State private var pickingPhoto = false
    @State private var photoItem: PhotosPickerItem?
    /// START YOUR TURN! shows at game start and after End Turn.
    @State private var showingStartTurn = true
    @State private var showingWinner = false
    @State private var showingJailGame = false
    @State private var bonusKind: BonusKind?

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
                        GlossyButton(title: "GET OUT OF JAIL",
                                     systemName: "lock.open.fill",
                                     fontSize: 22,
                                     lightColor: Theme.orangeTop,
                                     darkColor: Theme.orangeBottom) {
                            showingJailGame = true
                        }
                        HStack(spacing: 12) {
                            WhiteGlossyButton(title: "FREE PARKING",
                                              systemName: "car.fill",
                                              fontSize: 17) {
                                bonusKind = .freeParking
                            }
                            WhiteGlossyButton(title: "RAILROAD",
                                              systemName: "tram.fill",
                                              fontSize: 17) {
                                bonusKind = .railroad
                            }
                        }
                        actionGrid
                        passGOAndEndTurn
                        balances
                        bottomRow
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                }
                if showingStartTurn && !showingWinner {
                    StartTurnView(
                        onStart: { showingStartTurn = false },
                        onEndGame: { showingWinner = true }
                    )
                    .environmentObject(store)
                    .transition(.opacity)
                }
                if showingWinner {
                    WinnerView {
                        showingWinner = false
                        showingStartTurn = false
                        store.newGame()
                        onExitToTitle()
                    }
                    .environmentObject(store)
                    .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.25), value: showingStartTurn)
            .animation(.easeInOut(duration: 0.25), value: showingWinner)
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
                            } ?? 0,
                            onPickProperty: {
                                // Manual fallback when scanning
                                // won't read: pick from the list.
                                scannedPropertyCode = "MANUAL"
                            }) { code in
                // A re-scan of a known card resolves to the code
                // it was first linked under, flipped cells and
                // rotation notwithstanding.
                scannedPropertyCode = store.resolveScannedCode(code)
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
        .sheet(isPresented: $showingUnlink) {
            NavigationStack {
                List {
                    ForEach(store.linkedCards, id: \.code) { card in
                        Button(role: .destructive) {
                            store.unlinkCard(code: card.code)
                        } label: {
                            Label("Unlink \(card.name)",
                                  systemImage: "link.badge.plus")
                        }
                    }
                }
                .navigationTitle("Unlink a Card")
            }
        }
        .fullScreenCover(isPresented: $showingJailGame) {
            JailGameView()
                .environmentObject(store)
        }
        .sheet(item: $bonusKind) { kind in
            BonusGameView(kind: kind)
                .environmentObject(store)
        }
        .onAppear {
            if store.allCatalogPropertiesOwned {
                showingWinner = true
            }
        }
        .onChange(of: store.catalogOwnedCount) { _, count in
            if count >= PropertyCatalog.entries.count {
                showingWinner = true
            }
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
        .confirmationDialog("Reset the game?", isPresented: $confirmingReset, titleVisibility: .visible) {
            Button("Reset Game", role: .destructive) { store.resetGame() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This ends the game, clears everyone's money and properties, and deletes the player pictures. You'll have to put pictures on again at setup.")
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
                Button {
                    showingUnlink = true
                } label: {
                    Label("Unlink a Card", systemImage: "link.badge.plus")
                }
                Button {
                    showingWinner = true
                } label: {
                    Label("End Game Now", systemImage: "trophy.fill")
                }
                Button {
                    onExitToTitle()
                } label: {
                    Label("Title Screen", systemImage: "house.fill")
                }
                Button(role: .destructive) {
                    confirmingNewGame = true
                } label: {
                    Label("New Game", systemImage: "arrow.counterclockwise")
                }
                Button(role: .destructive) {
                    confirmingReset = true
                } label: {
                    Label("Reset", systemImage: "trash.fill")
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
                showingStartTurn = true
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

/// Shown after scanning a property card's marker.
/// Unowned: buy it (first scan links it with name + price).
/// Owned by someone else: pay rent. Yours: just says so.
struct PropertySheet: View {
    @EnvironmentObject private var store: GameStore
    @Environment(\.dismiss) private var dismiss
    let code: String

    /// The known code this scan matches, if any. Everything in
    /// the sheet works off this, never the raw scan.
    /// Set when he picks a property by hand (PICK PROPERTY):
    /// the sheet then works off that property's known card code,
    /// so ownership/rent line up with later scans.
    @State private var manualCode: String?
    private var resolvedCode: String {
        manualCode ?? store.resolveScannedCode(code)
    }

    @State private var name = ""
    @State private var amountText = ""
    /// Catalog property picked on first scan, if any. Typing a
    /// name by hand instead clears the pick.
    @State private var pickedPropertyName: String?
    @State private var showingAuction = false

    /// Set when this card belongs to somebody else: the sheet
    /// becomes the purple RENT DUE! screen.
    private var rentOwner: Player? {
        guard let owner = store.owner(ofProperty: resolvedCode),
              owner.id != store.currentPlayer?.id else { return nil }
        return owner
    }

    private var amount: Int { Int(amountText) ?? 0 }

    /// Names already linked to a scanned card, so the picker can
    /// mark them taken instead of linking a second card to them.
    private var linkedPropertyNames: Set<String> {
        Set(store.state.propertyNames.values)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                if rentOwner != nil {
                    PatternBackground(topColor: Theme.purpleTop,
                                      bottomColor: Theme.purpleBottom)
                } else {
                    PatternBackground()
                }
                ScrollView {
                    VStack(spacing: 16) {
                        if let owner = rentOwner {
                            rentDueView(owner: owner)
                        } else {
                            BannerView(text: "SCAN CARD", fontSize: 22)
                            if let current = store.currentPlayer {
                                BalancePill(player: current,
                                            propertyCount: store.propertyCount(for: current.id))
                            }
                            card
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(20)
                }
            }
            .navigationTitle(store.propertyName(for: resolvedCode) ?? "Property Card")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundColor(.white)
                }
            }
        }
        .presentationDetents([.large])
        .onAppear {
            // Known rent (Jetpack Soccer Field, M65) prefills the
            // rent field; it stays editable for a color-set rent.
            if amountText.isEmpty,
               let rent = PropertyCatalog.entry(
                   named: store.propertyName(for: resolvedCode))?.knownRent {
                amountText = "\(rent)"
            }
            // Pre-known / previously linked card: the app already
            // knows which property this is, so prefill its name.
            if name.isEmpty, let knownName = store.propertyName(for: resolvedCode) {
                name = knownName
                pickedPropertyName = knownName
            }
        }
        .onChange(of: name) { _, newName in
            if let pickedPropertyName, pickedPropertyName != newName {
                self.pickedPropertyName = nil
            }
        }
    }

    private var card: some View {
        VStack(spacing: 16) {
            if let owner = store.owner(ofProperty: resolvedCode) {
                ownedView(owner: owner)
            } else if store.players.contains(where: { $0.cardCode == resolvedCode }) {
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
            Text("First scan of this card — pick which property it is, and the app remembers it. Or type the name below.")
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            propertyPicker
            TextField("Property name", text: $name)
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .padding(12)
                .background(Color(red: 0.94, green: 0.96, blue: 0.94))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            amountField(placeholder: "Price")
            quickAmounts
            BlueGlossyButton(title: "Buy for \(amount.moneyText)", fontSize: 21) {
                store.buyProperty(code: resolvedCode, name: name, price: amount)
                dismiss()
            }
            .disabled(amount <= 0)
            .opacity(amount > 0 ? 1 : 0.5)
            WhiteGlossyButton(title: "AUCTION IT!",
                              systemName: "hammer.fill",
                              fontSize: 20) {
                showingAuction = true
            }
            .sheet(isPresented: $showingAuction) {
                AuctionSheet(code: resolvedCode, propertyName: name) {
                    dismiss()
                }
                .environmentObject(store)
            }
        }
    }

    /// The pre-loaded 22 properties, each with its color dot.
    /// One tap links this card's marker pattern to that property
    /// (via the name saved at buy time); later scans resolve to
    /// it automatically. Properties already linked to another
    /// card are marked and can't be picked again.
    private var propertyPicker: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())],
                  spacing: 8) {
            ForEach(PropertyCatalog.entries) { entry in
                let isPicked = pickedPropertyName == entry.name
                let isLinked = linkedPropertyNames.contains(entry.name)
                Button {
                    pick(entry)
                } label: {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(entry.color)
                            .frame(width: 16, height: 16)
                            .overlay(Circle().stroke(
                                Color.black.opacity(0.15), lineWidth: 1))
                        Text(entry.name)
                            .font(.system(size: 14, weight: .heavy,
                                          design: .rounded))
                            .foregroundColor(Theme.ink)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                        if isPicked {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(Theme.buttonBlue)
                        } else if isLinked {
                            Image(systemName: "link.circle.fill")
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 9)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(isPicked
                                ? Theme.gold.opacity(0.45)
                                : Color(red: 0.94, green: 0.96, blue: 0.94))
                    .clipShape(RoundedRectangle(cornerRadius: 12,
                                                style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(isPicked ? Theme.gold : Color.clear,
                                    lineWidth: 3)
                    )
                    .opacity(isLinked && !isPicked ? 0.45 : 1)
                }
                .buttonStyle(.plain)
                .disabled(isLinked && !isPicked)
            }
        }
    }

    private func pick(_ entry: PropertyCatalogEntry) {
        pickedPropertyName = entry.name
        name = entry.name
        if code == "MANUAL" {
            manualCode = PropertyCatalog.seededPatterns
                .first(where: { $0.value == entry.name })?.key
        }
        // Only Jetpack Soccer Field's rent is known (M65; M130
        // with the full pink set) — prefill it, still editable.
        // Every other property's price/rent is typed by hand.
        if let rent = entry.knownRent {
            amountText = "\(rent)"
        }
    }

    /// Purple RENT DUE! screen: payer pill, big property card
    /// in its catalog color, green OWNED BY bar, red PAY button.
    private func rentDueView(owner: Player) -> some View {
        let entry = PropertyCatalog.entry(
            named: store.propertyName(for: resolvedCode))
        let propertyName = store.propertyName(for: resolvedCode) ?? "Property"
        return VStack(spacing: 16) {
            BannerView(text: "RENT DUE!", fontSize: 32,
                       textColor: Theme.bannerRed)
            if let current = store.currentPlayer {
                BalancePill(player: current,
                            propertyCount: store.propertyCount(for: current.id))
            }
            VStack(spacing: 0) {
                Rectangle()
                    .fill(entry?.color ?? Color.gray)
                    .frame(height: 46)
                VStack(spacing: 8) {
                    Text(entry?.emoji ?? "🏠")
                        .font(.system(size: 84))
                    Text(propertyName)
                        .font(.roundedBlack(27))
                        .foregroundColor(Theme.ink)
                        .multilineTextAlignment(.center)
                    if let rent = entry?.knownRent {
                        Text("Rent \(rent.moneyText)")
                            .font(.system(size: 16, weight: .heavy,
                                          design: .rounded))
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.vertical, 18)
                .padding(.horizontal, 16)
            }
            .frame(maxWidth: .infinity)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(entry?.color ?? Color.gray, lineWidth: 5)
            )
            .shadow(color: Color.black.opacity(0.28), radius: 9, y: 5)

            HStack(spacing: 12) {
                Text("OWNED BY")
                    .font(.roundedBlack(19))
                    .foregroundColor(.white)
                PlayerAvatar(player: owner, size: 48, ringWidth: 3,
                             ringColor: .white)
                Text(owner.name)
                    .font(.roundedBlack(21))
                    .foregroundColor(.white)
                    .lineLimit(1)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(
                LinearGradient(colors: [Theme.bgGreen, Theme.bgGreenDark],
                               startPoint: .top, endPoint: .bottom)
            )
            .clipShape(Capsule())
            .overlay(Capsule().stroke(Color.white.opacity(0.6), lineWidth: 2))
            .shadow(color: Color.black.opacity(0.25), radius: 6, y: 3)

            VStack(spacing: 12) {
                amountField(placeholder: "Rent amount")
                quickAmounts
            }
            .padding(16)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: Color.black.opacity(0.22), radius: 8, y: 4)

            RedGlossyButton(title: "PAY \(amount.moneyText)", fontSize: 32) {
                store.payRent(code: resolvedCode, amount: amount)
                dismiss()
            }
            .disabled(amount <= 0)
            .opacity(amount > 0 ? 1 : 0.5)

            Button("Give back to bank", role: .destructive) {
                store.releaseProperty(code: resolvedCode)
                dismiss()
            }
            .font(.system(size: 15, weight: .heavy, design: .rounded))
            .foregroundColor(.white.opacity(0.85))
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
                    store.payRent(code: resolvedCode, amount: amount)
                    dismiss()
                }
                .disabled(amount <= 0)
                .opacity(amount > 0 ? 1 : 0.5)
            }
            Button("Give back to bank", role: .destructive) {
                store.releaseProperty(code: resolvedCode)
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

// MARK: - START YOUR TURN!

/// Shown at game start and after every End Turn: light blue
/// M-pattern, END GAME NOW top-left, gear top-right, white
/// banner with the current player's photo overlapping it,
/// the leaderboard, and a big START button into the
/// ROLL, MOVE, SCAN screen.
struct StartTurnView: View {
    @EnvironmentObject private var store: GameStore
    let onStart: () -> Void
    let onEndGame: () -> Void

    @State private var showingHistory = false
    @State private var confirmingEndGame = false

    var body: some View {
        ZStack {
            PatternBackground(topColor: Theme.skyTop,
                              bottomColor: Theme.skyBottom)
            ScrollView {
                VStack(spacing: 18) {
                    topBar
                    bannerWithPhoto
                    if let current = store.currentPlayer {
                        Text("\(current.token) \(current.name), you're up!")
                            .font(.roundedBlack(24))
                            .foregroundColor(.white)
                            .shadow(color: Color.black.opacity(0.3),
                                    radius: 4, y: 2)
                    }
                    LeaderboardPanel(
                        rows: store.leaderboard.map {
                            LeaderboardRow(
                                player: $0,
                                propertyCount: store.propertyCount(for: $0.id))
                        },
                        highlightPlayerID: store.currentPlayer?.id
                    )
                    BlueGlossyButton(title: "START",
                                     systemName: "play.fill",
                                     fontSize: 34) {
                        onStart()
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
        }
        .sheet(isPresented: $showingHistory) {
            HistoryView()
                .environmentObject(store)
        }
        .confirmationDialog("End the game now?",
                            isPresented: $confirmingEndGame,
                            titleVisibility: .visible) {
            Button("End Game", role: .destructive) { onEndGame() }
            Button("Keep Playing", role: .cancel) {}
        } message: {
            Text("The richest player wins.")
        }
    }

    private var topBar: some View {
        HStack(alignment: .top) {
            Button {
                confirmingEndGame = true
            } label: {
                Text("END GAME NOW")
                    .font(.roundedBlack(15))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 13)
                    .background(
                        LinearGradient(
                            colors: [Theme.buttonBlueLight,
                                     Theme.buttonBlueDark],
                            startPoint: .top, endPoint: .bottom)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 16,
                                                style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16,
                                         style: .continuous)
                            .stroke(Color.white.opacity(0.5), lineWidth: 1.5)
                    )
                    .shadow(color: Color.black.opacity(0.25), radius: 5, y: 3)
            }
            .buttonStyle(.plain)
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
            } label: {
                CircleIconLabel(systemName: "gearshape.fill")
            }
        }
    }

    /// White banner with the current player's photo circle
    /// overlapping its bottom edge.
    private var bannerWithPhoto: some View {
        VStack(spacing: 0) {
            BannerView(text: "START YOUR TURN!", fontSize: 30)
                .padding(.bottom, 34)
            if let current = store.currentPlayer {
                PlayerAvatar(player: current, size: 128, ringWidth: 7,
                             ringColor: .white)
                    .offset(y: -34)
                    .padding(.bottom, -34)
            }
        }
    }
}

// MARK: - THE WINNER!

/// Orange-red sunburst, confetti, huge winner photo, and
/// LEADERBOARD / DONE buttons. Richest player wins; DONE
/// ends the game and goes back to the title screen.
struct WinnerView: View {
    @EnvironmentObject private var store: GameStore
    let onDone: () -> Void

    @State private var showingLeaderboard = false

    var body: some View {
        ZStack {
            SunburstBackground()
            ConfettiView()
            ScrollView {
                VStack(spacing: 18) {
                    Text("🎉  THE WINNER!  🎉")
                        .font(.roundedBlack(40))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .shadow(color: Color.black.opacity(0.35),
                                radius: 5, y: 3)
                        .padding(.top, 18)
                    if let winner = store.winner {
                        BalancePill(
                            player: winner,
                            propertyCount: store.propertyCount(for: winner.id))
                        PlayerAvatar(player: winner, size: 250, ringWidth: 11,
                                     ringColor: Theme.logoYellow)
                        Text("\(winner.token) \(winner.name) wins!")
                            .font(.roundedBlack(32))
                            .foregroundColor(.white)
                            .shadow(color: Color.black.opacity(0.35),
                                    radius: 5, y: 3)
                    }
                    if showingLeaderboard {
                        LeaderboardPanel(
                            rows: store.leaderboard.map {
                                LeaderboardRow(
                                    player: $0,
                                    propertyCount: store.propertyCount(for: $0.id))
                            },
                            highlightPlayerID: store.winner?.id
                        )
                        .transition(.opacity)
                    }
                    HStack(spacing: 12) {
                        WhiteGlossyButton(title: "LEADERBOARD",
                                          systemName: "trophy.fill",
                                          fontSize: 19) {
                            withAnimation(.easeInOut(duration: 0.25)) {
                                showingLeaderboard.toggle()
                            }
                        }
                        BlueGlossyButton(title: "DONE",
                                         systemName: "checkmark.circle.fill",
                                         fontSize: 19) {
                            onDone()
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
        }
    }
}

// MARK: - Auction

/// Auction for a scanned unowned property: type each
/// player's bid (or tap +M10 / +M50), highest bid wins,
/// pays the bank, and takes the property.
struct AuctionSheet: View {
    @EnvironmentObject private var store: GameStore
    @Environment(\.dismiss) private var dismiss

    let code: String
    let propertyName: String
    /// Called after a sale so the scan sheet underneath closes too.
    let onSold: () -> Void

    @State private var bids: [UUID: String] = [:]

    private func bid(for player: Player) -> Int {
        Int(bids[player.id] ?? "") ?? 0
    }

    private var highestBid: Int {
        store.players.map { bid(for: $0) }.max() ?? 0
    }

    private var leaders: [Player] {
        guard highestBid > 0 else { return [] }
        return store.players.filter { bid(for: $0) == highestBid }
    }

    private var winner: Player? {
        leaders.count == 1 ? leaders.first : nil
    }

    var body: some View {
        NavigationStack {
            ZStack {
                PatternBackground(topColor: Theme.orangeTop,
                                  bottomColor: Theme.orangeBottom)
                ScrollView {
                    VStack(spacing: 16) {
                        BannerView(text: "AUCTION!", fontSize: 30,
                                   textColor: Theme.bannerRed)
                        Text(propertyName.isEmpty
                             ? "Highest bid wins this property!"
                             : "Highest bid wins \(propertyName)!")
                            .font(.roundedBlack(19))
                            .foregroundColor(.white)
                            .multilineTextAlignment(.center)
                            .shadow(color: Color.black.opacity(0.3),
                                    radius: 3, y: 2)
                        if propertyName.isEmpty {
                            Text("Tip: pick the property from the list first so the app remembers this card.")
                                .font(.system(size: 14, weight: .semibold,
                                              design: .rounded))
                                .foregroundColor(.white.opacity(0.9))
                                .multilineTextAlignment(.center)
                        }
                        ForEach(store.players) { player in
                            bidRow(player)
                        }
                        statusText
                        BlueGlossyButton(title: confirmTitle,
                                         systemName: "hammer.fill",
                                         fontSize: 22) {
                            confirm()
                        }
                        .disabled(winner == nil)
                        .opacity(winner == nil ? 0.5 : 1)
                        Spacer(minLength: 0)
                    }
                    .padding(20)
                }
            }
            .navigationTitle("Auction")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundColor(.white)
                }
            }
        }
        .presentationDetents([.large])
    }

    private func bidRow(_ player: Player) -> some View {
        let isLeading = winner?.id == player.id
        return VStack(spacing: 10) {
            HStack(spacing: 10) {
                PlayerAvatar(player: player, size: 46, ringWidth: 3)
                VStack(alignment: .leading, spacing: 1) {
                    Text(player.name)
                        .font(.system(size: 17, weight: .heavy,
                                      design: .rounded))
                        .foregroundColor(Theme.ink)
                        .lineLimit(1)
                    Text("Has \(player.balance.moneyText)")
                        .font(.system(size: 13, weight: .semibold,
                                      design: .rounded))
                        .foregroundColor(.secondary)
                }
                Spacer()
                if isLeading {
                    Label("WINNING", systemImage: "crown.fill")
                        .font(.system(size: 13, weight: .heavy,
                                      design: .rounded))
                        .foregroundColor(Theme.goldDark)
                }
                HStack(spacing: 4) {
                    Text("M")
                        .font(.roundedBlack(18))
                        .foregroundColor(Theme.bgGreenDark)
                    TextField("0", text: bidBinding(for: player))
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .font(.roundedBlack(20))
                        .foregroundColor(Theme.ink)
                        .frame(width: 76)
                }
                .padding(9)
                .background(Color(red: 0.94, green: 0.96, blue: 0.94))
                .clipShape(RoundedRectangle(cornerRadius: 12,
                                            style: .continuous))
            }
            HStack(spacing: 8) {
                ForEach([10, 50, 100], id: \.self) { step in
                    Button("+\(step.moneyText)") {
                        bids[player.id] = "\(bid(for: player) + step)"
                    }
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                    .padding(.vertical, 9)
                    .frame(maxWidth: .infinity)
                    .background(Color(red: 0.94, green: 0.96, blue: 0.94))
                    .foregroundColor(Theme.ink)
                    .clipShape(RoundedRectangle(cornerRadius: 12,
                                                style: .continuous))
                }
                Button("Clear") { bids[player.id] = "" }
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                    .padding(.vertical, 9)
                    .frame(maxWidth: .infinity)
                    .background(Color(red: 0.94, green: 0.96, blue: 0.94))
                    .foregroundColor(.red)
                    .clipShape(RoundedRectangle(cornerRadius: 12,
                                                style: .continuous))
            }
        }
        .padding(14)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(isLeading ? Theme.gold : Color.clear, lineWidth: 4)
        )
        .shadow(color: Color.black.opacity(0.20), radius: 6, y: 3)
    }

    private func bidBinding(for player: Player) -> Binding<String> {
        Binding(
            get: { bids[player.id] ?? "" },
            set: { bids[player.id] = $0.filter(\.isNumber) }
        )
    }

    @ViewBuilder
    private var statusText: some View {
        if leaders.count > 1 {
            Text("It's a tie at \(highestBid.moneyText) — somebody bid more!")
                .font(.roundedBlack(17))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
                .shadow(color: Color.black.opacity(0.3), radius: 3, y: 2)
        } else if let winner {
            Text("\(winner.token) \(winner.name) is winning at \(highestBid.moneyText)")
                .font(.roundedBlack(17))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
                .shadow(color: Color.black.opacity(0.3), radius: 3, y: 2)
        }
    }

    private var confirmTitle: String {
        guard let winner else { return "SOLD!" }
        return "SOLD to \(winner.name) for \(highestBid.moneyText)"
    }

    private func confirm() {
        guard let winner, highestBid > 0 else { return }
        store.auctionProperty(code: code, name: propertyName,
                              winnerID: winner.id, amount: highestBid)
        dismiss()
        onSold()
    }
}

// MARK: - GET OUT OF JAIL mini-game

/// Orange M-pattern, cream card, piggy bank, PRACTICE /
/// START. The game: drag the basket to catch falling piggy
/// banks for 20 seconds. START mode pays the current player
/// M10 per piggy caught; PRACTICE pays nothing.
struct JailGameView: View {
    @EnvironmentObject private var store: GameStore
    @Environment(\.dismiss) private var dismiss

    private enum Phase { case intro, playing, finished }

    private struct Piggy: Identifiable {
        let id = UUID()
        var xFraction: CGFloat
        var y: CGFloat
        var speed: CGFloat
    }

    @State private var phase: Phase = .intro
    @State private var practice = false
    @State private var score = 0
    @State private var timeLeft: Double = 20
    @State private var piggies: [Piggy] = []
    @State private var basketFraction: CGFloat = 0.5
    @State private var playWidth: CGFloat = 320
    @State private var spawnAccumulator: Double = 0
    @State private var rewardAwarded = false

    private let playHeight: CGFloat = 420
    private static let tick = Timer.publish(every: 0.05, on: .main,
                                            in: .common).autoconnect()

    private var reward: Int { score * 10 }

    var body: some View {
        ZStack {
            PatternBackground(topColor: Theme.orangeTop,
                              bottomColor: Theme.orangeBottom)
            ScrollView {
                VStack(spacing: 16) {
                    topBar
                    BannerView(text: "GET OUT OF JAIL!", fontSize: 28,
                               textColor: Theme.bannerRed)
                    if let current = store.currentPlayer {
                        BalancePill(
                            player: current,
                            propertyCount: store.propertyCount(for: current.id))
                    }
                    switch phase {
                    case .intro:
                        introCard
                    case .playing:
                        hud
                        playArea
                    case .finished:
                        finishedCard
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            .scrollDisabled(phase == .playing)
        }
        .onReceive(Self.tick) { _ in
            if phase == .playing { advance() }
        }
    }

    private var topBar: some View {
        HStack {
            CircleIconButton(systemName: "xmark") { dismiss() }
            Spacer()
            if phase == .playing {
                Text(practice ? "PRACTICE" : "FOR MONEY!")
                    .font(.roundedBlack(15))
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color.black.opacity(0.25))
                    .clipShape(Capsule())
            }
        }
    }

    private var introCard: some View {
        VStack(spacing: 14) {
            Text("🐷")
                .font(.system(size: 92))
            Text("Catch the piggy banks!")
                .font(.roundedBlack(24))
                .foregroundColor(Theme.ink)
                .multilineTextAlignment(.center)
            Text("Drag the basket 🧺 left and right to catch the falling piggy banks. You have 20 seconds. In START mode every piggy you catch pays you M10 — that's your bail money!")
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            HStack(spacing: 12) {
                WhiteGlossyButton(title: "PRACTICE", fontSize: 20) {
                    start(practice: true)
                }
                BlueGlossyButton(title: "START", fontSize: 20) {
                    start(practice: false)
                }
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity)
        .background(Theme.cream)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(Color.white, lineWidth: 3)
        )
        .shadow(color: Color.black.opacity(0.28), radius: 9, y: 5)
    }

    private var hud: some View {
        HStack(spacing: 12) {
            Text("⏱ \(max(0, Int(timeLeft.rounded(.up))))")
                .font(.roundedBlack(22))
                .foregroundColor(timeLeft <= 5 ? .red : Theme.ink)
                .padding(.horizontal, 18)
                .padding(.vertical, 9)
                .background(Color.white)
                .clipShape(Capsule())
                .shadow(color: Color.black.opacity(0.2), radius: 5, y: 3)
            Text("🐷 × \(score)")
                .font(.roundedBlack(22))
                .foregroundColor(Theme.ink)
                .padding(.horizontal, 18)
                .padding(.vertical, 9)
                .background(Color.white)
                .clipShape(Capsule())
                .shadow(color: Color.black.opacity(0.2), radius: 5, y: 3)
        }
    }

    private var playArea: some View {
        GeometryReader { geo in
            ZStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Theme.cream)
                // Jail bars across the top.
                HStack(spacing: 26) {
                    ForEach(0..<9, id: \.self) { _ in
                        Rectangle()
                            .fill(Color.gray.opacity(0.55))
                            .frame(width: 7, height: 54)
                    }
                }
                .frame(maxWidth: .infinity)
                .position(x: geo.size.width / 2, y: 27)
                ForEach(piggies) { piggy in
                    Text("🐷")
                        .font(.system(size: 46))
                        .position(x: piggy.xFraction * geo.size.width,
                                  y: piggy.y)
                }
                Text("🧺")
                    .font(.system(size: 62))
                    .position(x: basketFraction * geo.size.width,
                              y: playHeight - 40)
            }
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(Color.white, lineWidth: 3)
            )
            .shadow(color: Color.black.opacity(0.28), radius: 9, y: 5)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let fraction = value.location.x / max(geo.size.width, 1)
                        basketFraction = min(max(fraction, 0.08), 0.92)
                    }
            )
            .onAppear { playWidth = geo.size.width }
            .onChange(of: geo.size.width) { _, width in
                playWidth = width
            }
        }
        .frame(height: playHeight)
    }

    private var finishedCard: some View {
        VStack(spacing: 14) {
            Text(score > 0 ? "🔓" : "🔒")
                .font(.system(size: 76))
            Text(score > 0 ? "You're out!" : "Still in jail!")
                .font(.roundedBlack(28))
                .foregroundColor(Theme.ink)
            Text("You caught \(score) piggy bank\(score == 1 ? "" : "s").")
                .font(.system(size: 17, weight: .heavy, design: .rounded))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            if practice {
                Text("Practice mode — no money. Tap START to play for M10 a piggy!")
                    .font(.system(size: 15, weight: .semibold,
                                  design: .rounded))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            } else if reward > 0 {
                Text("+\(reward.moneyText) bail money!")
                    .font(.roundedBlack(26))
                    .foregroundColor(Theme.bgGreenDark)
            }
            HStack(spacing: 12) {
                WhiteGlossyButton(title: "PRACTICE", fontSize: 18) {
                    start(practice: true)
                }
                BlueGlossyButton(title: "START", fontSize: 18) {
                    start(practice: false)
                }
            }
            BlueGlossyButton(title: "DONE", fontSize: 22) {
                dismiss()
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity)
        .background(Theme.cream)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(Color.white, lineWidth: 3)
        )
        .shadow(color: Color.black.opacity(0.28), radius: 9, y: 5)
    }

    // MARK: Game logic

    private func start(practice: Bool) {
        self.practice = practice
        score = 0
        timeLeft = 20
        piggies = []
        basketFraction = 0.5
        spawnAccumulator = 0
        rewardAwarded = false
        phase = .playing
    }

    private func advance() {
        let dt = 0.05
        timeLeft -= dt
        spawnAccumulator += dt
        if spawnAccumulator >= 0.7 {
            spawnAccumulator = 0
            let elapsed = 20 - timeLeft
            piggies.append(Piggy(
                xFraction: CGFloat.random(in: 0.1...0.9),
                y: 30,
                speed: 150 + CGFloat.random(in: 0...90)
                    + CGFloat(elapsed) * 4))
        }
        var remaining: [Piggy] = []
        for var piggy in piggies {
            piggy.y += piggy.speed * CGFloat(dt)
            let basketY = playHeight - 40
            let caught = piggy.y > basketY - 34 && piggy.y < basketY + 26
                && abs(piggy.xFraction - basketFraction) * playWidth < 58
            if caught {
                score += 1
            } else if piggy.y < playHeight + 30 {
                remaining.append(piggy)
            }
        }
        piggies = remaining
        if timeLeft <= 0 {
            finish()
        }
    }

    private func finish() {
        phase = .finished
        piggies = []
        guard !practice, reward > 0, !rewardAwarded else { return }
        rewardAwarded = true
        store.collectBonus(
            amount: reward,
            summary: "got out of jail catching \(score) piggy banks")
    }
}

// MARK: - Free Parking / Railroad mini-games

enum BonusKind: String, Identifiable {
    case freeParking
    case railroad

    var id: String { rawValue }

    var title: String {
        switch self {
        case .freeParking: return "FREE PARKING!"
        case .railroad: return "RAILROAD RIDE!"
        }
    }

    var emoji: String {
        switch self {
        case .freeParking: return "🚗"
        case .railroad: return "🚂"
        }
    }

    var instructions: String {
        switch self {
        case .freeParking:
            return "Tap the car every time it pops up. You have 15 seconds, and in START mode every tap pays you M5 from the parking pot!"
        case .railroad:
            return "Tap the train every time it pops up. You have 15 seconds, and in START mode every tap pays you M5 for the ride!"
        }
    }

    var bonusSummary: String {
        switch self {
        case .freeParking: return "hit Free Parking"
        case .railroad: return "rode the railroad"
        }
    }
}

/// Simple tap-the-target game behind the FREE PARKING and
/// RAILROAD buttons: the emoji jumps around for 15 seconds,
/// START mode pays M5 a tap, PRACTICE pays nothing.
struct BonusGameView: View {
    @EnvironmentObject private var store: GameStore
    @Environment(\.dismiss) private var dismiss
    let kind: BonusKind

    private enum Phase { case intro, playing, finished }

    @State private var phase: Phase = .intro
    @State private var practice = false
    @State private var score = 0
    @State private var timeLeft: Double = 15
    @State private var targetX: CGFloat = 0.5
    @State private var targetY: CGFloat = 0.5
    @State private var jumpAccumulator: Double = 0
    @State private var rewardAwarded = false

    private let playHeight: CGFloat = 380
    private static let tick = Timer.publish(every: 0.05, on: .main,
                                            in: .common).autoconnect()

    private var reward: Int { score * 5 }

    var body: some View {
        NavigationStack {
            ZStack {
                if kind == .freeParking {
                    PatternBackground()
                } else {
                    PatternBackground(topColor: Theme.skyTop,
                                      bottomColor: Theme.skyBottom)
                }
                ScrollView {
                    VStack(spacing: 16) {
                        BannerView(text: kind.title, fontSize: 28,
                                   textColor: Theme.bannerRed)
                        if let current = store.currentPlayer {
                            BalancePill(
                                player: current,
                                propertyCount: store.propertyCount(for: current.id))
                        }
                        switch phase {
                        case .intro:
                            introCard
                        case .playing:
                            hud
                            playArea
                        case .finished:
                            finishedCard
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(20)
                }
            }
            .navigationTitle(kind.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                        .foregroundColor(.white)
                }
            }
        }
        .presentationDetents([.large])
        .onReceive(Self.tick) { _ in
            if phase == .playing { advance() }
        }
    }

    private var introCard: some View {
        VStack(spacing: 14) {
            Text(kind.emoji)
                .font(.system(size: 92))
            Text(kind.instructions)
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            HStack(spacing: 12) {
                WhiteGlossyButton(title: "PRACTICE", fontSize: 20) {
                    start(practice: true)
                }
                BlueGlossyButton(title: "START", fontSize: 20) {
                    start(practice: false)
                }
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity)
        .background(Theme.cream)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(Color.white, lineWidth: 3)
        )
        .shadow(color: Color.black.opacity(0.28), radius: 9, y: 5)
    }

    private var hud: some View {
        HStack(spacing: 12) {
            Text("⏱ \(max(0, Int(timeLeft.rounded(.up))))")
                .font(.roundedBlack(22))
                .foregroundColor(timeLeft <= 5 ? .red : Theme.ink)
                .padding(.horizontal, 18)
                .padding(.vertical, 9)
                .background(Color.white)
                .clipShape(Capsule())
                .shadow(color: Color.black.opacity(0.2), radius: 5, y: 3)
            Text("\(kind.emoji) × \(score)")
                .font(.roundedBlack(22))
                .foregroundColor(Theme.ink)
                .padding(.horizontal, 18)
                .padding(.vertical, 9)
                .background(Color.white)
                .clipShape(Capsule())
                .shadow(color: Color.black.opacity(0.2), radius: 5, y: 3)
            if practice {
                Text("PRACTICE")
                    .font(.roundedBlack(14))
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.black.opacity(0.25))
                    .clipShape(Capsule())
            }
        }
    }

    private var playArea: some View {
        GeometryReader { geo in
            ZStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Theme.cream)
                Button {
                    score += 1
                    jump()
                } label: {
                    Text(kind.emoji)
                        .font(.system(size: 74))
                        .frame(width: 104, height: 104)
                        .background(Color.white)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(Theme.gold, lineWidth: 4))
                        .shadow(color: Color.black.opacity(0.22),
                                radius: 6, y: 3)
                }
                .buttonStyle(.plain)
                .position(x: targetX * geo.size.width,
                          y: targetY * playHeight)
            }
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(Color.white, lineWidth: 3)
            )
            .shadow(color: Color.black.opacity(0.28), radius: 9, y: 5)
        }
        .frame(height: playHeight)
    }

    private var finishedCard: some View {
        VStack(spacing: 14) {
            Text(kind.emoji)
                .font(.system(size: 76))
            Text("Time's up!")
                .font(.roundedBlack(28))
                .foregroundColor(Theme.ink)
            Text("You tapped it \(score) time\(score == 1 ? "" : "s").")
                .font(.system(size: 17, weight: .heavy, design: .rounded))
                .foregroundColor(.secondary)
            if practice {
                Text("Practice mode — no money. Tap START to play for M5 a tap!")
                    .font(.system(size: 15, weight: .semibold,
                                  design: .rounded))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            } else if reward > 0 {
                Text("+\(reward.moneyText)!")
                    .font(.roundedBlack(26))
                    .foregroundColor(Theme.bgGreenDark)
            }
            HStack(spacing: 12) {
                WhiteGlossyButton(title: "PRACTICE", fontSize: 18) {
                    start(practice: true)
                }
                BlueGlossyButton(title: "START", fontSize: 18) {
                    start(practice: false)
                }
            }
            BlueGlossyButton(title: "DONE", fontSize: 22) {
                dismiss()
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity)
        .background(Theme.cream)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(Color.white, lineWidth: 3)
        )
        .shadow(color: Color.black.opacity(0.28), radius: 9, y: 5)
    }

    // MARK: Game logic

    private func start(practice: Bool) {
        self.practice = practice
        score = 0
        timeLeft = 15
        jumpAccumulator = 0
        rewardAwarded = false
        jump()
        phase = .playing
    }

    private func jump() {
        targetX = CGFloat.random(in: 0.18...0.82)
        targetY = CGFloat.random(in: 0.16...0.84)
        jumpAccumulator = 0
    }

    private func advance() {
        timeLeft -= 0.05
        jumpAccumulator += 0.05
        if jumpAccumulator >= 0.9 {
            jump()
        }
        if timeLeft <= 0 {
            finish()
        }
    }

    private func finish() {
        phase = .finished
        guard !practice, reward > 0, !rewardAwarded else { return }
        rewardAwarded = true
        store.collectBonus(amount: reward, summary: kind.bonusSummary)
    }
}
