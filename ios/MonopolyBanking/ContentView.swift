import SwiftUI

/// Launch always lands on the title screen first. YES (or
/// "Play anyway") goes to setup, or back into the game that
/// was already running.
struct ContentView: View {
    @EnvironmentObject private var store: GameStore
    @State private var showingTitle = true

    var body: some View {
        Group {
            if showingTitle {
                TitleView {
                    showingTitle = false
                }
            } else if store.isSetupComplete {
                GameView(onExitToTitle: { showingTitle = true })
            } else {
                SetupView()
            }
        }
    }
}

/// Title screen in the style of the official app's opening:
/// red/orange diagonal stripes, red banner logo, an original
/// drawn board panel, and the "Do you own the board game?"
/// speech card. All artwork is drawn shapes / emoji here.
struct TitleView: View {
    @EnvironmentObject private var store: GameStore
    let onPlay: () -> Void

    @State private var saidNo = false
    @State private var confirmingReset = false
    @State private var showingHowTo = false

    var body: some View {
        ZStack {
            DiagonalStripesBackground()
            ScrollView {
                VStack(spacing: 18) {
                    topBar
                    AppLogoView()
                    BoardHeroPanel()
                    speechCard
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
        }
        .confirmationDialog("Reset the game?",
                            isPresented: $confirmingReset,
                            titleVisibility: .visible) {
            Button("Reset Game", role: .destructive) { store.resetGame() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This ends the game, clears everyone's money and properties, and deletes the player pictures. You'll have to put pictures on again at setup.")
        }
        .alert("How to play", isPresented: $showingHowTo) {
            Button("Got it", role: .cancel) {}
        } message: {
            Text("Roll the dice, move your token, then tap SCAN and point the camera at the property card. The app keeps everyone's money, rent, and properties.")
        }
    }

    private var topBar: some View {
        HStack {
            Spacer()
            Menu {
                Button {
                    showingHowTo = true
                } label: {
                    Label("How to Play", systemImage: "questionmark.circle")
                }
                if store.isSetupComplete {
                    Button {
                        onPlay()
                    } label: {
                        Label("Continue Game", systemImage: "play.fill")
                    }
                }
                if !store.players.isEmpty {
                    Button(role: .destructive) {
                        confirmingReset = true
                    } label: {
                        Label("Reset", systemImage: "trash.fill")
                    }
                }
            } label: {
                CircleIconLabel(systemName: "gearshape.fill")
            }
        }
    }

    /// White rounded speech card with a little tail on top.
    private var speechCard: some View {
        VStack(spacing: 16) {
            if saidNo {
                Text("No board game? No problem!")
                    .font(.roundedBlack(24))
                    .foregroundColor(Theme.ink)
                    .multilineTextAlignment(.center)
                Text("You can still use this as the bank — set up your players and track money, rent, and properties right here in the app.")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                BlueGlossyButton(title: "PLAY ANYWAY", fontSize: 24) {
                    onPlay()
                }
                Button("Back") { saidNo = false }
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .foregroundColor(Theme.buttonBlue)
            } else {
                Text("Do you own the board game?")
                    .font(.roundedBlack(26))
                    .foregroundColor(Theme.ink)
                    .multilineTextAlignment(.center)
                HStack(spacing: 14) {
                    WhiteGlossyButton(title: "NO", fontSize: 26) {
                        saidNo = true
                    }
                    BlueGlossyButton(title: "YES", fontSize: 26) {
                        onPlay()
                    }
                }
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(alignment: .top) {
            // Speech-bubble tail pointing up at the board panel.
            Triangle()
                .fill(Color.white)
                .frame(width: 34, height: 18)
                .offset(y: -16)
        }
        .shadow(color: Color.black.opacity(0.28), radius: 9, y: 5)
        .padding(.bottom, 24)
    }
}

/// Small upward triangle for the speech-card tail.
private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

#Preview {
    ContentView()
        .environmentObject(GameStore())
}
