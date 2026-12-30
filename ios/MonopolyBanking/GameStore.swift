import Foundation

/// Holds the whole game and saves it to a JSON file in Documents,
/// so closing the app never loses players, balances, or whose turn it is.
final class GameStore: ObservableObject {
    @Published private(set) var state: GameState {
        didSet { save() }
    }

    private let saveURL: URL

    init() {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        saveURL = documents.appendingPathComponent("monopoly-banking-game.json")
        if let data = try? Data(contentsOf: saveURL),
           let decoded = try? JSONDecoder().decode(GameState.self, from: data) {
            state = decoded
        } else {
            state = GameState()
        }
    }

    // MARK: - Derived

    var players: [Player] { state.players }
    var transactions: [GameTransaction] { state.transactions }
    var isSetupComplete: Bool { state.isSetupComplete && !state.players.isEmpty }

    var currentPlayer: Player? {
        guard state.players.indices.contains(state.currentPlayerIndex) else { return nil }
        return state.players[state.currentPlayerIndex]
    }

    /// How many property cards a player owns (for the balance pill).
    func propertyCount(for playerID: UUID) -> Int {
        state.propertyOwners.values.filter { $0 == playerID }.count
    }

    /// The properties a player owns, sorted by name (for Trade & Sell).
    func propertiesOwned(by playerID: UUID) -> [OwnedProperty] {
        state.propertyOwners
            .filter { $0.value == playerID }
            .map { OwnedProperty(code: $0.key, name: state.propertyNames[$0.key] ?? "Property") }
            .sorted { $0.name < $1.name }
    }

    /// Sets (or clears) a player's photo.
    func setPhoto(playerID: UUID, photoData: Data?) {
        var next = state
        guard let index = next.players.firstIndex(where: { $0.id == playerID }) else { return }
        next.players[index].photoData = photoData
        state = next
    }

    // MARK: - Setup

    func startGame(players: [Player], startingBalance: Int) {
        var fresh = GameState()
        fresh.players = players.map { player in
            var copy = player
            copy.balance = startingBalance
            return copy
        }
        fresh.startingBalance = startingBalance
        fresh.currentPlayerIndex = 0
        fresh.transactions = []
        fresh.propertyOwners = [:]
        fresh.propertyNames = [:]
        fresh.isSetupComplete = true
        state = fresh
    }

    /// Back to setup, keeping the same players so a rematch is one tap.
    func newGame() {
        var next = state
        next.isSetupComplete = false
        next.currentPlayerIndex = 0
        next.transactions = []
        next.propertyOwners = [:]
        next.propertyNames = [:]
        next.players = next.players.map { player in
            var copy = player
            copy.balance = next.startingBalance
            return copy
        }
        state = next
    }

    // MARK: - Turn flow (no Start button anywhere)

    func endTurn() {
        guard !state.players.isEmpty else { return }
        var next = state
        next.currentPlayerIndex = (next.currentPlayerIndex + 1) % next.players.count
        state = next
    }

    // MARK: - Money actions
    // The current player is already known, so none of these ever
    // ask anyone to scan or re-identify a card.

    func buy(amount: Int) {
        guard let player = currentPlayer, amount > 0 else { return }
        apply(summary: "\(player.name) bought for \(amount.moneyText)",
              changes: [BalanceChange(playerID: player.id, delta: -amount)])
    }

    func payBank(amount: Int) {
        guard let player = currentPlayer, amount > 0 else { return }
        apply(summary: "\(player.name) paid the bank \(amount.moneyText)",
              changes: [BalanceChange(playerID: player.id, delta: -amount)])
    }

    func collectFromBank(amount: Int) {
        guard let player = currentPlayer, amount > 0 else { return }
        apply(summary: "\(player.name) collected \(amount.moneyText)",
              changes: [BalanceChange(playerID: player.id, delta: amount)])
    }

    func payPlayer(recipientID: UUID, amount: Int) {
        guard let payer = currentPlayer, amount > 0,
              let recipient = state.players.first(where: { $0.id == recipientID }),
              recipient.id != payer.id else { return }
        apply(summary: "\(payer.name) paid \(recipient.name) \(amount.moneyText)",
              changes: [
                  BalanceChange(playerID: payer.id, delta: -amount),
                  BalanceChange(playerID: recipient.id, delta: amount)
              ])
    }

    // MARK: - Property cards (QR scan)

    func owner(ofProperty code: String) -> Player? {
        guard let id = state.propertyOwners[code] else { return nil }
        return state.players.first(where: { $0.id == id })
    }

    func propertyName(for code: String) -> String? {
        state.propertyNames[code]
    }

    func buyProperty(code: String, name: String, price: Int) {
        guard let player = currentPlayer, price > 0,
              state.propertyOwners[code] == nil else { return }
        var next = state
        next.propertyOwners[code] = player.id
        if !name.isEmpty { next.propertyNames[code] = name }
        state = next
        let label = name.isEmpty ? "a property" : name
        apply(summary: "\(player.name) bought \(label) for \(price.moneyText)",
              changes: [BalanceChange(playerID: player.id, delta: -price)])
    }

    func payRent(code: String, amount: Int) {
        guard let payer = currentPlayer, amount > 0,
              let owner = owner(ofProperty: code), owner.id != payer.id else { return }
        let label = propertyName(for: code) ?? "rent"
        apply(summary: "\(payer.name) paid \(owner.name) \(amount.moneyText) rent (\(label))",
              changes: [
                  BalanceChange(playerID: payer.id, delta: -amount),
                  BalanceChange(playerID: owner.id, delta: amount)
              ])
    }

    func releaseProperty(code: String) {
        var next = state
        next.propertyOwners.removeValue(forKey: code)
        state = next
    }

    /// Current player sells one of their properties back to the bank.
    func sellPropertyToBank(code: String, amount: Int) {
        guard let player = currentPlayer, amount >= 0,
              state.propertyOwners[code] == player.id else { return }
        let label = propertyName(for: code) ?? "a property"
        var next = state
        next.propertyOwners.removeValue(forKey: code)
        state = next
        apply(summary: "\(player.name) sold \(label) to the bank for \(amount.moneyText)",
              changes: [BalanceChange(playerID: player.id, delta: amount)])
    }

    /// Current player trades one of their properties to another
    /// player, who pays them the agreed amount (M0 = a gift).
    func tradeProperty(code: String, to recipientID: UUID, amount: Int) {
        guard let player = currentPlayer, amount >= 0,
              state.propertyOwners[code] == player.id,
              let recipient = state.players.first(where: { $0.id == recipientID }),
              recipient.id != player.id else { return }
        let label = propertyName(for: code) ?? "a property"
        var next = state
        next.propertyOwners[code] = recipient.id
        state = next
        apply(summary: "\(player.name) traded \(label) to \(recipient.name) for \(amount.moneyText)",
              changes: [
                  BalanceChange(playerID: recipient.id, delta: -amount),
                  BalanceChange(playerID: player.id, delta: amount)
              ])
    }

    func passGO() {
        guard let player = currentPlayer else { return }
        apply(summary: "\(player.name) passed GO +\(200.moneyText)",
              changes: [BalanceChange(playerID: player.id, delta: 200)])
    }

    func undoLast() {
        guard let last = state.transactions.last else { return }
        var next = state
        for change in last.changes {
            if let index = next.players.firstIndex(where: { $0.id == change.playerID }) {
                next.players[index].balance -= change.delta
            }
        }
        next.transactions.removeLast()
        state = next
    }

    // MARK: - Internals

    private func apply(summary: String, changes: [BalanceChange]) {
        var next = state
        for change in changes {
            if let index = next.players.firstIndex(where: { $0.id == change.playerID }) {
                next.players[index].balance += change.delta
            }
        }
        next.transactions.append(
            GameTransaction(date: Date(), summary: summary, changes: changes)
        )
        state = next
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(state) else { return }
        try? data.write(to: saveURL, options: .atomic)
    }
}
