import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: GameStore

    var body: some View {
        Group {
            if store.isSetupComplete {
                GameView()
            } else {
                SetupView()
            }
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(GameStore())
}
