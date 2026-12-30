import Foundation

/// A scanned card marker: "MARKER:" plus 81 bits (9x9 grid,
/// row-major, 1 = white cell) fingerprinted from the black square
/// printed on each card. The same physical card never reads back
/// bit-for-bit identical — alignment and lighting flip a few
/// cells, and the card may be held rotated — so matching is
/// fuzzy: a scan resolves to a known code when it is close
/// (small Hamming distance, any quarter-turn) and clearly closer
/// to that code than to any other known card.
enum MarkerCode {
    static let prefix = "MARKER:"
    static let gridSize = 9
    /// Most flipped cells (of 81; the 32 border cells are always
    /// black, so this is really of the 49 inner cells) a re-scan
    /// may differ by and still count as the same card.
    static let maxMatchDistance = 10
    /// The best match must beat the runner-up by at least this
    /// much, or the scan is treated as a new, unknown card.
    static let minMatchMargin = 4

    static func bits(from code: String) -> [Bool]? {
        guard code.hasPrefix(prefix) else { return nil }
        let digits = code.dropFirst(prefix.count)
        guard digits.count == gridSize * gridSize,
              digits.allSatisfy({ $0 == "0" || $0 == "1" }) else { return nil }
        return digits.map { $0 == "1" }
    }

    /// One clockwise quarter-turn of the grid.
    static func rotated(_ bits: [Bool]) -> [Bool] {
        var turned = [Bool](repeating: false, count: bits.count)
        for row in 0..<gridSize {
            for col in 0..<gridSize {
                turned[row * gridSize + col] =
                    bits[(gridSize - 1 - col) * gridSize + row]
            }
        }
        return turned
    }

    static func distance(_ a: [Bool], _ b: [Bool]) -> Int {
        var count = 0
        for index in 0..<min(a.count, b.count) where a[index] != b[index] {
            count += 1
        }
        return count
    }

    /// Smallest distance over the four rotations, so a card held
    /// sideways or upside down still matches its first scan.
    static func matchDistance(scanned: [Bool], known: [Bool]) -> Int {
        var best = distance(scanned, known)
        var turned = known
        for _ in 0..<3 {
            turned = rotated(turned)
            best = min(best, distance(scanned, turned))
        }
        return best
    }

    /// Resolves a fresh scan to a known code when it is close
    /// enough to one (and unambiguously so); otherwise returns
    /// the scan unchanged, meaning "new card, link it now".
    /// Non-marker codes (typed codes, QR/barcode) pass through.
    static func bestMatch(for code: String, among knownCodes: [String]) -> String {
        guard let scanned = bits(from: code) else { return code }
        var scored: [(code: String, distance: Int)] = []
        for known in Set(knownCodes) {
            guard let knownBits = bits(from: known) else { continue }
            scored.append((code: known,
                           distance: matchDistance(scanned: scanned,
                                                   known: knownBits)))
        }
        scored.sort { $0.distance < $1.distance }
        guard let best = scored.first, best.distance <= maxMatchDistance
        else { return code }
        if best.distance == 0 { return best.code }
        if let runnerUp = scored.dropFirst().first,
           runnerUp.distance - best.distance < minMatchMargin {
            return code
        }
        return best.code
    }
}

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
           var decoded = try? JSONDecoder().decode(GameState.self, from: data) {
            // Pre-known cards stay known even in older saved games;
            // links Tristen made himself are never overwritten.
            let unlinked = Set(UserDefaults.standard.stringArray(
                forKey: "unlinkedSeededCodes") ?? [])
            for (code, name) in PropertyCatalog.seededPatterns
            where decoded.propertyNames[code] == nil
                && !unlinked.contains(code) {
                decoded.propertyNames[code] = name
            }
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

    /// Players richest first (ties: most properties, then
    /// setup order) for the leaderboard and winner screens.
    var leaderboard: [Player] {
        state.players.enumerated()
            .sorted { lhs, rhs in
                if lhs.element.balance != rhs.element.balance {
                    return lhs.element.balance > rhs.element.balance
                }
                let lhsHouses = propertyCount(for: lhs.element.id)
                let rhsHouses = propertyCount(for: rhs.element.id)
                if lhsHouses != rhsHouses { return lhsHouses > rhsHouses }
                return lhs.offset < rhs.offset
            }
            .map(\.element)
    }

    /// The richest player — the winner when the game ends.
    var winner: Player? { leaderboard.first }

    /// How many of the 22 catalog properties are owned by
    /// somebody. Typed-in names outside the catalog don't count.
    var catalogOwnedCount: Int {
        let catalogNames = Set(PropertyCatalog.entries.map(\.name))
        return state.propertyOwners.keys.filter { code in
            guard let name = state.propertyNames[code] else { return false }
            return catalogNames.contains(name)
        }.count
    }

    var allCatalogPropertiesOwned: Bool {
        catalogOwnedCount >= PropertyCatalog.entries.count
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
        // Linked card patterns survive into the new game: a card
        // linked once stays recognized. Only ownership resets.
        fresh.propertyNames = state.propertyNames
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
        next.players = next.players.map { player in
            var copy = player
            copy.balance = next.startingBalance
            return copy
        }
        state = next
    }

    /// Settings > Reset: ends the game and restarts fresh, AND
    /// deletes every player's picture, so at setup each player
    /// has to put a picture on again. Balances, property
    /// ownership, and history are cleared. Linked property-card
    /// patterns are kept (they are card links, not pictures), so
    /// cards linked once stay recognized in the next game.
    /// Linked cards (code -> display name), for Settings unlink.
    var linkedCards: [(code: String, name: String)] {
        state.propertyNames
            .map { (code: $0.key, name: $0.value) }
            .sorted { $0.name < $1.name }
    }

    /// Forget one card link. Seeded cards stay forgotten (the
    /// code is remembered) until scanned and linked again.
    func unlinkCard(code: String) {
        var next = state
        next.propertyNames[code] = nil
        if PropertyCatalog.seededPatterns[code] != nil {
            var unlinked = UserDefaults.standard.stringArray(
                forKey: "unlinkedSeededCodes") ?? []
            if !unlinked.contains(code) { unlinked.append(code) }
            UserDefaults.standard.set(unlinked,
                                      forKey: "unlinkedSeededCodes")
        }
        state = next
    }

    func resetGame() {
        var next = state
        next.isSetupComplete = false
        next.currentPlayerIndex = 0
        next.transactions = []
        next.propertyOwners = [:]
        next.players = next.players.map { player in
            var copy = player
            copy.balance = next.startingBalance
            copy.photoData = nil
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

    // MARK: - Property cards (marker scan)

    /// Maps a fresh scan to the code it was first linked under:
    /// a marker scan close to a known property or player card
    /// resolves to that known code, so ownership, rent, and
    /// player-card checks recognize the same physical card on
    /// later scans. Unknown scans come back unchanged.
    func resolveScannedCode(_ code: String) -> String {
        let known = Array(state.propertyOwners.keys)
            + Array(state.propertyNames.keys)
            + state.players.map(\.cardCode)
        return MarkerCode.bestMatch(for: code, among: known)
    }

    func owner(ofProperty code: String) -> Player? {
        guard let id = state.propertyOwners[resolveScannedCode(code)]
        else { return nil }
        return state.players.first(where: { $0.id == id })
    }

    func propertyName(for code: String) -> String? {
        state.propertyNames[resolveScannedCode(code)]
    }

    func buyProperty(code scannedCode: String, name: String, price: Int) {
        let code = resolveScannedCode(scannedCode)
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

    /// Auction win: the highest bidder (not always the current
    /// player) pays the bank and takes the property.
    func auctionProperty(code scannedCode: String, name: String,
                         winnerID: UUID, amount: Int) {
        let code = resolveScannedCode(scannedCode)
        guard amount > 0, state.propertyOwners[code] == nil,
              let winner = state.players.first(where: { $0.id == winnerID })
        else { return }
        var next = state
        next.propertyOwners[code] = winner.id
        if !name.isEmpty { next.propertyNames[code] = name }
        state = next
        let label = name.isEmpty ? "a property" : name
        apply(summary: "\(winner.name) won \(label) at auction for \(amount.moneyText)",
              changes: [BalanceChange(playerID: winner.id, delta: -amount)])
    }

    func payRent(code scannedCode: String, amount: Int) {
        let code = resolveScannedCode(scannedCode)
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
        next.propertyOwners.removeValue(forKey: resolveScannedCode(code))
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

    /// Mini-game reward for the current player (jail escape,
    /// free parking, railroad ride). Recorded in history and
    /// undoable like any other money move.
    func collectBonus(amount: Int, summary: String) {
        guard let player = currentPlayer, amount > 0 else { return }
        apply(summary: "\(player.name) \(summary) +\(amount.moneyText)",
              changes: [BalanceChange(playerID: player.id, delta: amount)])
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
