import SwiftUI
import UIKit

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
    /// Optional player photo (downscaled JPEG). Optional so saved
    /// games from before photos existed still decode fine.
    var photoData: Data? = nil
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

/// A property card owned by a player, for lists like Trade & Sell.
struct OwnedProperty: Identifiable, Equatable {
    let code: String
    let name: String
    var id: String { code }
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

// MARK: - Theme (original styling, bright green + glossy blue)

enum Theme {
    /// Bright green backdrop, lighter at the top.
    static let bgGreen = Color(red: 0.20, green: 0.78, blue: 0.32)
    static let bgGreenDark = Color(red: 0.06, green: 0.58, blue: 0.24)
    /// Darker green ring around the big player photo.
    static let ringGreen = Color(red: 0.03, green: 0.45, blue: 0.18)
    /// Glossy blue buttons, light at the top to dark at the bottom.
    static let buttonBlueLight = Color(red: 0.30, green: 0.66, blue: 1.00)
    static let buttonBlue = Color(red: 0.05, green: 0.45, blue: 0.96)
    static let buttonBlueDark = Color(red: 0.02, green: 0.30, blue: 0.82)
    static let ink = Color(red: 0.08, green: 0.10, blue: 0.12)
    static let gold = Color(red: 0.98, green: 0.76, blue: 0.14)
    static let cream = Color(red: 0.98, green: 0.96, blue: 0.88)
    static let boardGreen = Color(red: 0.04, green: 0.42, blue: 0.24)
    static let deepGreen = Color(red: 0.02, green: 0.28, blue: 0.16)
}

extension Int {
    /// "M1410" / "-M200"
    var moneyText: String {
        self < 0 ? "-M\(abs(self))" : "M\(self)"
    }
}

extension Font {
    /// Bold rounded type used across the app.
    static func roundedBlack(_ size: CGFloat) -> Font {
        .system(size: size, weight: .black, design: .rounded)
    }
}

// MARK: - Photo helper

enum PhotoHelper {
    /// Shrinks a picked photo to at most ~512px on its long side
    /// and re-encodes it as JPEG, so saved games stay small.
    static func downscaledJPEG(from data: Data, maxDimension: CGFloat = 512) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let size = image.size
        let longest = max(size.width, size.height)
        guard longest > maxDimension, longest > 0 else {
            return image.jpegData(compressionQuality: 0.8)
        }
        let scale = maxDimension / longest
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        let resized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
        return resized.jpegData(compressionQuality: 0.8)
    }
}

// MARK: - Shared components
// These live here so no new files need adding to the Xcode project.

/// Bright green backdrop with a repeating rotated "M" pattern.
struct PatternBackground: View {
    var body: some View {
        GeometryReader { geo in
            ZStack {
                LinearGradient(
                    colors: [Theme.bgGreen, Theme.bgGreenDark],
                    startPoint: .top,
                    endPoint: .bottom
                )
                pattern(size: geo.size)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .ignoresSafeArea()
    }

    private func pattern(size: CGSize) -> some View {
        let spacing: CGFloat = 54
        let cols = Int(size.width / spacing) + 2
        let rows = Int(size.height / spacing) + 2
        return ZStack {
            ForEach(0..<rows, id: \.self) { row in
                ForEach(0..<cols, id: \.self) { col in
                    Text("M")
                        .font(.roundedBlack(34))
                        .foregroundColor(Color.white.opacity((row + col) % 2 == 0 ? 0.12 : 0.07))
                        .rotationEffect(.degrees(-18))
                        .position(
                            x: CGFloat(col) * spacing + (row % 2 == 0 ? 0 : spacing / 2),
                            y: CGFloat(row) * spacing
                        )
                }
            }
        }
        .frame(width: size.width, height: size.height)
    }
}

/// White rounded banner with bold dark text, e.g. "ROLL, MOVE, SCAN".
struct BannerView: View {
    let text: String
    var fontSize: CGFloat = 26

    var body: some View {
        Text(text)
            .font(.roundedBlack(fontSize))
            .foregroundColor(Theme.ink)
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 28)
            .padding(.vertical, 14)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: Color.black.opacity(0.18), radius: 6, y: 3)
    }
}

/// Circular player photo with a green ring. Falls back to the
/// player's token on their color when no photo is set.
struct PlayerAvatar: View {
    var photoData: Data?
    var token: String
    var color: PlayerColor
    var size: CGFloat = 64
    var ringWidth: CGFloat = 4
    var ringColor: Color = Theme.ringGreen

    init(player: Player, size: CGFloat = 64, ringWidth: CGFloat = 4,
         ringColor: Color = Theme.ringGreen) {
        self.photoData = player.photoData
        self.token = player.token
        self.color = player.color
        self.size = size
        self.ringWidth = ringWidth
        self.ringColor = ringColor
    }

    init(photoData: Data?, token: String, color: PlayerColor,
         size: CGFloat = 64, ringWidth: CGFloat = 4,
         ringColor: Color = Theme.ringGreen) {
        self.photoData = photoData
        self.token = token
        self.color = color
        self.size = size
        self.ringWidth = ringWidth
        self.ringColor = ringColor
    }

    var body: some View {
        ZStack {
            Circle().fill(ringColor)
            content
                .frame(width: size - ringWidth * 2, height: size - ringWidth * 2)
                .clipShape(Circle())
                .overlay(
                    Circle().stroke(Color.white, lineWidth: max(2, ringWidth * 0.5))
                )
        }
        .frame(width: size, height: size)
        .shadow(color: Color.black.opacity(0.25), radius: 6, y: 3)
    }

    @ViewBuilder
    private var content: some View {
        if let photoData, let image = UIImage(data: photoData) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        } else {
            ZStack {
                LinearGradient(
                    colors: [color.color.opacity(0.75), color.color],
                    startPoint: .top,
                    endPoint: .bottom
                )
                Text(token)
                    .font(.system(size: size * 0.42))
            }
        }
    }
}

/// White capsule: avatar + balance + property count.
struct BalancePill: View {
    let player: Player
    var propertyCount: Int = 0

    var body: some View {
        HStack(spacing: 10) {
            PlayerAvatar(player: player, size: 42, ringWidth: 3)
            Text(player.balance.moneyText)
                .font(.roundedBlack(24))
                .foregroundColor(player.balance < 0 ? .red : Theme.ink)
            Divider()
                .frame(height: 26)
            Image(systemName: "house.fill")
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(Theme.bgGreenDark)
            Text("\(propertyCount)")
                .font(.roundedBlack(22))
                .foregroundColor(Theme.ink)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color.white)
        .clipShape(Capsule())
        .shadow(color: Color.black.opacity(0.20), radius: 6, y: 3)
    }
}

/// Blue glossy circle with a white SF Symbol, e.g. gear / back.
struct CircleIconLabel: View {
    let systemName: String
    var size: CGFloat = 50

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.42, weight: .bold))
            .foregroundColor(.white)
            .frame(width: size, height: size)
            .background(
                LinearGradient(
                    colors: [Theme.buttonBlueLight, Theme.buttonBlueDark],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .clipShape(Circle())
            .overlay(
                Circle().stroke(Color.white.opacity(0.55), lineWidth: 1.5)
            )
            .shadow(color: Color.black.opacity(0.25), radius: 5, y: 3)
    }
}

struct CircleIconButton: View {
    let systemName: String
    var size: CGFloat = 50
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            CircleIconLabel(systemName: systemName, size: size)
        }
        .buttonStyle(.plain)
    }
}

/// Big glossy blue button with bold rounded white text.
struct BlueGlossyButton: View {
    let title: String
    var systemName: String? = nil
    var fontSize: CGFloat = 28
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let systemName {
                    Image(systemName: systemName)
                }
                Text(title)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
            }
            .font(.roundedBlack(fontSize))
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, fontSize * 0.62)
            .padding(.horizontal, 16)
            .background(
                LinearGradient(
                    colors: [Theme.buttonBlueLight, Theme.buttonBlue, Theme.buttonBlueDark],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(alignment: .top) {
                Capsule()
                    .fill(Color.white.opacity(0.35))
                    .frame(height: fontSize * 0.5)
                    .padding(.horizontal, 20)
                    .padding(.top, 6)
                    .blur(radius: 2)
            }
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Color.white.opacity(0.45), lineWidth: 1.5)
            )
            .shadow(color: Color.black.opacity(0.28), radius: 7, y: 4)
        }
        .buttonStyle(.plain)
    }
}

/// Big glossy white button with bold rounded dark text.
struct WhiteGlossyButton: View {
    let title: String
    var systemName: String? = nil
    var fontSize: CGFloat = 24
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let systemName {
                    Image(systemName: systemName)
                }
                Text(title)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
            }
            .font(.roundedBlack(fontSize))
            .foregroundColor(Theme.ink)
            .frame(maxWidth: .infinity)
            .padding(.vertical, fontSize * 0.62)
            .padding(.horizontal, 16)
            .background(
                LinearGradient(
                    colors: [Color.white, Color(red: 0.88, green: 0.92, blue: 0.96)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Color.white.opacity(0.7), lineWidth: 1.5)
            )
            .shadow(color: Color.black.opacity(0.22), radius: 7, y: 4)
        }
        .buttonStyle(.plain)
    }
}
