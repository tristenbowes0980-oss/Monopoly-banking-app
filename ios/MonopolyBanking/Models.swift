import SwiftUI

// MARK: - Player colors

enum PlayerColor: String, CaseIterable, Codable, Identifiable {
    case red, blue, green, orange, purple, pink

    var id: String { rawValue }

    var displayName: String { rawValue.capitalized }

    var color: Color {
        switch self {
        case .red: return Color(red: 0.85, green: 0.16, blue: 0.16)
        case .blue: return Color(red: 0.10, green: 0.35, blue: 0.90)
        case .green: return Color(red: 0.05, green: 0.60, blue: 0.25)
        case .orange: return Color(red: 0.95, green: 0.50, blue: 0.05)
        case .purple: return Color(red: 0.50, green: 0.20, blue: 0.80)
        case .pink: return Color(red: 0.92, green: 0.30, blue: 0.60)
        }
    }
}

// MARK: - Player

struct Player: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String
    var color: PlayerColor
    var token: String
    var balance: Int
    /// The card linked to this player once, during setup.
    /// After setup the app never asks for it again.
    var cardCode: String
}

// MARK: - Transactions

struct BalanceChange: Codable, Equatable {
    var playerID: UUID
    var delta: Int
}

struct GameTransaction: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var date: Date
    var summary: String
    var changes: [BalanceChange]
}

// MARK: - Whole game state (saved to disk)

struct GameState: Codable {
    var players: [Player] = []
    var currentPlayerIndex: Int = 0
    var transactions: [GameTransaction] = []
    var startingBalance: Int = 1500
    var isSetupComplete: Bool = false
    /// Property card QR code -> owning player. Empty = bank owns it.
    var propertyOwners: [String: UUID] = [:]
    /// Property card QR code -> name typed when it was bought.
    var propertyNames: [String: String] = [:]
}

// MARK: - Theme (original styling)

enum Theme {
    static let boardGreen = Color(red: 0.04, green: 0.42, blue: 0.24)
    static let deepGreen = Color(red: 0.02, green: 0.28, blue: 0.16)
    static let cream = Color(red: 0.98, green: 0.96, blue: 0.88)
    static let gold = Color(red: 0.98, green: 0.76, blue: 0.14)
    static let ink = Color(red: 0.10, green: 0.12, blue: 0.10)
}

extension Int {
    /// "$1,500" / "-$200"
    var moneyText: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        let number = formatter.string(from: NSNumber(value: abs(self))) ?? "\(abs(self))"
        return self < 0 ? "-$\(number)" : "$\(number)"
    }
}
