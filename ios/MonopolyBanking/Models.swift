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

// MARK: - Property catalog (Tristen's cards)

/// One property in the pre-loaded catalog. On the first scan of a
/// card's marker, Tristen picks which property it is from this
/// list once; the app then remembers pattern -> property. Only
/// Jetpack Soccer Field's rent is known (M65, M130 for the full
/// color set); every other rent/price is typed in by hand.
struct PropertyCatalogEntry: Identifiable, Equatable {
    let name: String
    let colorName: String
    var knownRent: Int? = nil

    var id: String { name }

    var color: Color {
        switch colorName {
        case "yellow": return Color(red: 0.95, green: 0.78, blue: 0.10)
        case "green": return Color(red: 0.10, green: 0.62, blue: 0.28)
        case "blue": return Color(red: 0.08, green: 0.28, blue: 0.85)
        case "brown": return Color(red: 0.45, green: 0.26, blue: 0.12)
        case "red": return Color(red: 0.85, green: 0.16, blue: 0.16)
        case "light blue": return Color(red: 0.45, green: 0.78, blue: 0.95)
        case "pink": return Color(red: 0.92, green: 0.30, blue: 0.60)
        case "orange": return Color(red: 0.95, green: 0.50, blue: 0.05)
        default: return Color.gray
        }
    }
}

enum PropertyCatalog {
    static let entries: [PropertyCatalogEntry] = [
        PropertyCatalogEntry(name: "Art Fort", colorName: "yellow"),
        PropertyCatalogEntry(name: "Hovercraft Racetrack", colorName: "green"),
        PropertyCatalogEntry(name: "Robot Lab", colorName: "green"),
        PropertyCatalogEntry(name: "The Moon", colorName: "blue"),
        PropertyCatalogEntry(name: "Ice Cream Skating Rink", colorName: "brown"),
        PropertyCatalogEntry(name: "Puppy Sanctuary", colorName: "red"),
        PropertyCatalogEntry(name: "Giant Aquarium", colorName: "light blue"),
        PropertyCatalogEntry(name: "Chocolate Factory", colorName: "brown"),
        PropertyCatalogEntry(name: "Skyscraper Waterslide", colorName: "light blue"),
        PropertyCatalogEntry(name: "Life-Sized Sandcastle", colorName: "light blue"),
        PropertyCatalogEntry(name: "Alien Skate Park", colorName: "pink"),
        PropertyCatalogEntry(name: "Trampoline Mansion", colorName: "pink"),
        PropertyCatalogEntry(name: "Jetpack Soccer Field", colorName: "pink",
                             knownRent: 65),
        PropertyCatalogEntry(name: "Musical Obstacle Course", colorName: "yellow"),
        PropertyCatalogEntry(name: "Rocket Launch Pad", colorName: "blue"),
        PropertyCatalogEntry(name: "Infinite Snack Generator", colorName: "orange"),
        PropertyCatalogEntry(name: "Gaming Hideout", colorName: "orange"),
        PropertyCatalogEntry(name: "Dinosaur Park", colorName: "red"),
        PropertyCatalogEntry(name: "Mythical Stable", colorName: "red"),
        PropertyCatalogEntry(name: "Movie Studio", colorName: "yellow"),
        PropertyCatalogEntry(name: "VR Roller Coaster", colorName: "orange"),
        PropertyCatalogEntry(name: "Time Machine", colorName: "green")
    ]


    /// Pre-known card markers, extracted from a photo of Tristen's
    /// actual 22 property cards (9x9 grid, 1 = white cell; Jetpack
    /// Soccer Field cross-checked against its close-up photo).
    /// Scanning one of his cards resolves to the property name
    /// automatically; the link-once picker is only for cards that
    /// don't match a seeded or previously linked pattern.
    static let seededPatterns: [String: String] = [
        "MARKER:000000000010111100011111110011001100001001100010111100001001110000101110000000000": "Art Fort",
        "MARKER:000000000000100110001100100011110010010000100010100110010000010011100010000000000": "Hovercraft Racetrack",
        "MARKER:000000000000000000011110000001100110011011000011101100001000110010110110000000000": "Robot Lab",
        "MARKER:000000000001000110001101010000100000010001110010110010011100110001110100000000000": "The Moon",
        "MARKER:000000000011100100000001100011111100000100110011100100000000100010101100000000000": "Ice Cream Skating Rink",
        "MARKER:000000000000000010000010010010011100000010110010000100010100000001101000000000000": "Puppy Sanctuary",
        "MARKER:000000000010100110000110010011000000010110110001111110001001010000110000000000000": "Giant Aquarium",
        "MARKER:000000000011011100010101110000011010010010100001011100001010000000101010000000000": "Chocolate Factory",
        "MARKER:000000000011000110001011110000011110001100010000110010010010010001011000000000000": "Skyscraper Waterslide",
        "MARKER:000000000010011110001010100010001010001110100011000100011101000010011110000000000": "Life-Sized Sandcastle",
        "MARKER:000000000000111100001010000001011010010110000010001000001011110001101100000000000": "Alien Skate Park",
        "MARKER:000000000001011000001000000000000100010000100000110100011001110010111000000000000": "Trampoline Mansion",
        "MARKER:000000000011010010010110100011101110011001100011110100010100010000100000000000000": "Jetpack Soccer Field",
        "MARKER:000000000011010010011111000000011000000101110000100000011111100000101100000000000": "Musical Obstacle Course",
        "MARKER:000000000000111010001001000000010010001011100010011110000001110010100110000000000": "Rocket Launch Pad",
        "MARKER:000000000011110100010000000000110100000110000000101110010100100001000010000000000": "Infinite Snack Generator",
        "MARKER:000000000010001000010000010011000110011101010001101000010110100001111000000000000": "Gaming Hideout",
        "MARKER:000000000010011110000010010000100010000001000001100010000011100001100110000000000": "Dinosaur Park",
        "MARKER:000000000001010100001111000011011010001110010001110100001000110011000010000000000": "Mythical Stable",
        "MARKER:000000000011001110000001000001000000010110110000000100011010100001011110000000000": "Movie Studio",
        "MARKER:000000000010111010010110010001101100000110000011010110001110000011111100000000000": "VR Roller Coaster",
        "MARKER:000000000000111000000111110001010010010101110001100100000001000001001100000000000": "Time Machine"
    ]

    static func entry(named name: String?) -> PropertyCatalogEntry? {
        guard let name else { return nil }
        return entries.first { $0.name == name }
    }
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
    var propertyNames: [String: String] = PropertyCatalog.seededPatterns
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

/// Bright backdrop with a repeating rotated "M" pattern.
/// Defaults to the green game-screen look; other screens pass
/// their own pair (light blue, purple, orange...).
struct PatternBackground: View {
    var topColor: Color = Theme.bgGreen
    var bottomColor: Color = Theme.bgGreenDark

    var body: some View {
        GeometryReader { geo in
            ZStack {
                LinearGradient(
                    colors: [topColor, bottomColor],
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
    var textColor: Color = Theme.ink

    var body: some View {
        Text(text)
            .font(.roundedBlack(fontSize))
            .foregroundColor(textColor)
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

// MARK: - Extra theme colors (title / turn / rent / winner screens)

extension Theme {
    static let bannerRed = Color(red: 0.85, green: 0.10, blue: 0.12)
    static let bannerRedDark = Color(red: 0.62, green: 0.04, blue: 0.08)
    static let titleOrange = Color(red: 0.97, green: 0.45, blue: 0.08)
    static let skyTop = Color(red: 0.45, green: 0.78, blue: 0.97)
    static let skyBottom = Color(red: 0.16, green: 0.55, blue: 0.92)
    static let purpleTop = Color(red: 0.58, green: 0.30, blue: 0.88)
    static let purpleBottom = Color(red: 0.36, green: 0.14, blue: 0.68)
    static let orangeTop = Color(red: 0.99, green: 0.62, blue: 0.16)
    static let orangeBottom = Color(red: 0.94, green: 0.38, blue: 0.06)
    static let goldDark = Color(red: 0.88, green: 0.58, blue: 0.05)
    static let logoYellow = Color(red: 1.00, green: 0.82, blue: 0.10)
}

// MARK: - Property emoji (original picks, no copied artwork)

extension PropertyCatalogEntry {
    var emoji: String {
        switch name {
        case "Art Fort": return "🎨"
        case "Hovercraft Racetrack": return "🏁"
        case "Robot Lab": return "🤖"
        case "The Moon": return "🌕"
        case "Ice Cream Skating Rink": return "🍦"
        case "Puppy Sanctuary": return "🐶"
        case "Giant Aquarium": return "🐠"
        case "Chocolate Factory": return "🍫"
        case "Skyscraper Waterslide": return "🛝"
        case "Life-Sized Sandcastle": return "🏖️"
        case "Alien Skate Park": return "👽"
        case "Trampoline Mansion": return "🏰"
        case "Jetpack Soccer Field": return "⚽"
        case "Musical Obstacle Course": return "🎵"
        case "Rocket Launch Pad": return "🚀"
        case "Infinite Snack Generator": return "🍿"
        case "Gaming Hideout": return "🎮"
        case "Dinosaur Park": return "🦖"
        case "Mythical Stable": return "🦄"
        case "Movie Studio": return "🎬"
        case "VR Roller Coaster": return "🎢"
        case "Time Machine": return "⏰"
        default: return "🏠"
        }
    }
}

// MARK: - More glossy buttons

/// Glossy button in any color pair (red PAY, orange jail...).
struct GlossyButton: View {
    let title: String
    var systemName: String? = nil
    var fontSize: CGFloat = 24
    let lightColor: Color
    let darkColor: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let systemName {
                    Image(systemName: systemName)
                }
                Text(title)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .font(.roundedBlack(fontSize))
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, fontSize * 0.62)
            .padding(.horizontal, 16)
            .background(
                LinearGradient(
                    colors: [lightColor, darkColor],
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

struct RedGlossyButton: View {
    let title: String
    var systemName: String? = nil
    var fontSize: CGFloat = 28
    let action: () -> Void

    var body: some View {
        GlossyButton(title: title, systemName: systemName,
                     fontSize: fontSize,
                     lightColor: Color(red: 0.98, green: 0.32, blue: 0.28),
                     darkColor: Theme.bannerRedDark,
                     action: action)
    }
}

// MARK: - Title-screen pieces (all drawn, original)

/// Red/orange diagonal stripes for the title screen.
struct DiagonalStripesBackground: View {
    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let stripeWidth: CGFloat = 56
            let count = Int((size.width + size.height) / stripeWidth) + 3
            ZStack {
                LinearGradient(
                    colors: [Theme.titleOrange, Theme.bannerRed,
                             Theme.bannerRedDark],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                ForEach(0..<count, id: \.self) { index in
                    Rectangle()
                        .fill(Color.white.opacity(index % 2 == 0 ? 0.13 : 0.05))
                        .frame(width: stripeWidth * 0.55,
                               height: size.height * 1.8)
                        .rotationEffect(.degrees(28))
                        .position(x: CGFloat(index) * stripeWidth
                                      - size.height * 0.35,
                                  y: size.height / 2)
                }
            }
            .frame(width: size.width, height: size.height)
            .clipped()
        }
        .ignoresSafeArea()
    }
}

/// Red banner logo: white MONOPOLY in a red box, yellow
/// outlined APP BANKING underneath. Text only, drawn here.
struct AppLogoView: View {
    var body: some View {
        VStack(spacing: 4) {
            Text("MONOPOLY")
                .font(.roundedBlack(46))
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 22)
                .padding(.vertical, 8)
                .background(
                    LinearGradient(
                        colors: [Color(red: 0.96, green: 0.22, blue: 0.18),
                                 Theme.bannerRedDark],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: 12,
                                            style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.white, lineWidth: 3)
                )
                .shadow(color: Color.black.opacity(0.35), radius: 7, y: 4)
                .rotationEffect(.degrees(-2))
            outlinedText("APP BANKING")
        }
    }

    /// Yellow letters with a dark outline, faked by stacking
    /// offset copies behind the front text.
    private func outlinedText(_ text: String) -> some View {
        let offsets: [CGSize] = [
            CGSize(width: -2, height: 0), CGSize(width: 2, height: 0),
            CGSize(width: 0, height: -2), CGSize(width: 0, height: 2),
            CGSize(width: -2, height: -2), CGSize(width: 2, height: 2),
            CGSize(width: -2, height: 2), CGSize(width: 2, height: -2)
        ]
        return ZStack {
            ForEach(Array(offsets.enumerated()), id: \.offset) { _, offset in
                Text(text)
                    .font(.roundedBlack(32))
                    .tracking(3)
                    .foregroundColor(Theme.bannerRedDark)
                    .offset(offset)
            }
            Text(text)
                .font(.roundedBlack(32))
                .tracking(3)
                .foregroundColor(Theme.logoYellow)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .shadow(color: Color.black.opacity(0.3), radius: 4, y: 2)
    }
}

/// Simple original board-game hero panel: a cream board with
/// colored squares around the edge and emoji in the middle.
/// Drawn shapes only — no copied game artwork.
struct BoardHeroPanel: View {
    private let palette: [Color] = [
        Color(red: 0.85, green: 0.16, blue: 0.16),
        Color(red: 0.95, green: 0.50, blue: 0.05),
        Color(red: 0.95, green: 0.78, blue: 0.10),
        Color(red: 0.10, green: 0.62, blue: 0.28),
        Color(red: 0.45, green: 0.78, blue: 0.95),
        Color(red: 0.08, green: 0.28, blue: 0.85),
        Color(red: 0.92, green: 0.30, blue: 0.60),
        Color(red: 0.50, green: 0.20, blue: 0.80)
    ]

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            ZStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Theme.cream)
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(Theme.boardGreen, lineWidth: 6)
                ForEach(Array(squareCenters(size: size).enumerated()),
                        id: \.offset) { index, center in
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(palette[index % palette.count])
                        .overlay(
                            RoundedRectangle(cornerRadius: 6,
                                             style: .continuous)
                                .stroke(Color.white, lineWidth: 2)
                        )
                        .frame(width: 32, height: 32)
                        .position(center)
                }
                VStack(spacing: 2) {
                    Text("🎲")
                        .font(.system(size: 58))
                    Text("🏠  🚗  💰")
                        .font(.system(size: 30))
                    Text("ROLL • MOVE • SCAN")
                        .font(.roundedBlack(16))
                        .foregroundColor(Theme.boardGreen)
                }
                .position(x: size.width / 2, y: size.height / 2)
            }
        }
        .frame(height: 232)
        .shadow(color: Color.black.opacity(0.30), radius: 9, y: 5)
    }

    /// Centers of the colored squares around the board edge.
    private func squareCenters(size: CGSize) -> [CGPoint] {
        let inset: CGFloat = 30
        let across = 8
        let down = 5
        var points: [CGPoint] = []
        for i in 0..<across {
            let x = inset + (size.width - inset * 2)
                * CGFloat(i) / CGFloat(across - 1)
            points.append(CGPoint(x: x, y: inset))
            points.append(CGPoint(x: x, y: size.height - inset))
        }
        for i in 1..<(down - 1) {
            let y = inset + (size.height - inset * 2)
                * CGFloat(i) / CGFloat(down - 1)
            points.append(CGPoint(x: inset, y: y))
            points.append(CGPoint(x: size.width - inset, y: y))
        }
        return points
    }
}

// MARK: - Leaderboard panel

struct LeaderboardRow: Identifiable {
    let player: Player
    let propertyCount: Int
    var id: UUID { player.id }
}

/// Gold header, red body, one white pill per player.
/// Rows arrive already sorted richest first.
struct LeaderboardPanel: View {
    let rows: [LeaderboardRow]
    var highlightPlayerID: UUID? = nil

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text("🏆")
                    .font(.system(size: 22))
                Text("LEADERBOARD")
                    .font(.roundedBlack(22))
                    .foregroundColor(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                LinearGradient(colors: [Theme.logoYellow, Theme.goldDark],
                               startPoint: .top, endPoint: .bottom)
            )
            VStack(spacing: 10) {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    pill(rank: index + 1, row: row)
                }
            }
            .padding(14)
            .background(
                LinearGradient(
                    colors: [Color(red: 0.88, green: 0.18, blue: 0.16),
                             Theme.bannerRedDark],
                    startPoint: .top, endPoint: .bottom)
            )
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.white, lineWidth: 3)
        )
        .shadow(color: Color.black.opacity(0.30), radius: 9, y: 5)
    }

    private func pill(rank: Int, row: LeaderboardRow) -> some View {
        let isHighlighted = row.player.id == highlightPlayerID
        return HStack(spacing: 10) {
            Text("\(rank)")
                .font(.roundedBlack(17))
                .foregroundColor(.white)
                .frame(width: 28, height: 28)
                .background(rank == 1 ? Theme.goldDark : Color.gray)
                .clipShape(Circle())
            PlayerAvatar(player: row.player, size: 46, ringWidth: 3)
            Text(row.player.name)
                .font(.system(size: 17, weight: .heavy, design: .rounded))
                .foregroundColor(Theme.ink)
                .lineLimit(1)
            Spacer(minLength: 4)
            Image(systemName: "house.fill")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(Theme.bgGreenDark)
            Text("\(row.propertyCount)")
                .font(.roundedBlack(17))
                .foregroundColor(Theme.ink)
            Text(row.player.balance.moneyText)
                .font(.roundedBlack(18))
                .foregroundColor(row.player.balance < 0
                                 ? .red : Theme.bgGreenDark)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(Color.white)
        .clipShape(Capsule())
        .overlay(
            Capsule().stroke(isHighlighted ? Theme.logoYellow : Color.clear,
                             lineWidth: 4)
        )
        .shadow(color: Color.black.opacity(0.18), radius: 4, y: 2)
    }
}

// MARK: - Winner-screen pieces

/// Orange-red sunburst with drawn rays.
struct SunburstBackground: View {
    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let reach = max(size.width, size.height)
            ZStack {
                LinearGradient(
                    colors: [Theme.orangeTop, Theme.bannerRed,
                             Theme.bannerRedDark],
                    startPoint: .top,
                    endPoint: .bottom
                )
                ForEach(0..<24, id: \.self) { index in
                    Rectangle()
                        .fill(Color.white.opacity(index % 2 == 0 ? 0.14 : 0.0))
                        .frame(width: reach * 0.09, height: reach)
                        .offset(y: -reach / 2)
                        .rotationEffect(.degrees(Double(index) * 15))
                        .position(x: size.width / 2, y: size.height * 0.42)
                }
            }
            .frame(width: size.width, height: size.height)
            .clipped()
        }
        .ignoresSafeArea()
    }
}

/// Scattered confetti bits, drawn shapes in fixed spots so
/// they don't jump around on redraw.
struct ConfettiView: View {
    private let palette: [Color] = [
        Theme.logoYellow, Theme.buttonBlue, Theme.bgGreen,
        Color(red: 0.92, green: 0.30, blue: 0.60), Color.white,
        Theme.titleOrange
    ]

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            ZStack {
                ForEach(0..<70, id: \.self) { index in
                    confettiBit(index: index, size: size)
                }
            }
            .frame(width: size.width, height: size.height)
            .clipped()
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private func fraction(_ seed: Double) -> CGFloat {
        let value = abs(sin(seed * 12.9898) * 43758.5453)
        return CGFloat(value.truncatingRemainder(dividingBy: 1))
    }

    @ViewBuilder
    private func confettiBit(index: Int, size: CGSize) -> some View {
        let x = fraction(Double(index) + 1) * size.width
        let y = fraction(Double(index) + 101) * size.height
        let color = palette[index % palette.count]
        let angle = Double(index * 47 % 180)
        if index % 3 == 0 {
            Circle()
                .fill(color)
                .frame(width: 9, height: 9)
                .position(x: x, y: y)
        } else {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(color)
                .frame(width: 14, height: 6)
                .rotationEffect(.degrees(angle))
                .position(x: x, y: y)
        }
    }
}
