import SwiftUI
import PhotosUI

private struct DraftPlayer: Identifiable {
    var id = UUID()
    var name: String = ""
    var color: PlayerColor
    var token: String
    var cardCode: String = ""
    var photoData: Data? = nil
}

struct SetupView: View {
    @EnvironmentObject private var store: GameStore

    @State private var drafts: [DraftPlayer] = []
    @State private var startingBalanceText: String = "1500"
    @State private var scanningDraftID: UUID?
    @State private var photoDraftID: UUID?
    @State private var pickingPhoto = false
    @State private var photoItem: PhotosPickerItem?

    /// Token choices in the official app's lineup. Players
    /// saved with an older token (🎩, 👞) keep it — see
    /// tokenChoices(for:) — until they pick a new one.
    private let tokens = ["🐱", "🚗", "🐧", "🐶", "🚢", "🦖"]

    private func tokenChoices(for current: String) -> [String] {
        tokens.contains(current) ? tokens : [current] + tokens
    }

    var body: some View {
        NavigationStack {
            ZStack {
                PatternBackground()
                ScrollView {
                    VStack(spacing: 16) {
                        header
                        startingMoneyCard
                        ForEach($drafts) { $draft in
                            playerCard(draft: $draft)
                        }
                        if drafts.count < 6 {
                            WhiteGlossyButton(title: "Add Player (\(drafts.count)/6)",
                                              systemName: "plus.circle.fill",
                                              fontSize: 20) {
                                addDraft()
                            }
                        }
                        BlueGlossyButton(title: "START GAME",
                                         systemName: "play.fill",
                                         fontSize: 28) {
                            startGame()
                        }
                        .padding(.bottom, 24)
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                }
            }
            .navigationBarHidden(true)
        }
        .onAppear(perform: loadDraftsIfNeeded)
        .sheet(item: scanningBinding) { wrapper in
            CardScannerView { code in
                if let index = drafts.firstIndex(where: { $0.id == wrapper.id }) {
                    // Re-scanning a card already linked to a draft
                    // (this one or another) resolves to that first
                    // code instead of storing a near-duplicate.
                    drafts[index].cardCode = MarkerCode.bestMatch(
                        for: code,
                        among: drafts.map(\.cardCode))
                }
                scanningDraftID = nil
            }
        }
        .photosPicker(isPresented: $pickingPhoto, selection: $photoItem, matching: .images)
        .onChange(of: photoItem) { _, newItem in
            guard let newItem, let draftID = photoDraftID else { return }
            Task {
                let loaded = try? await newItem.loadTransferable(type: Data.self)
                if let data = loaded ?? nil,
                   let jpeg = PhotoHelper.downscaledJPEG(from: data) {
                    await MainActor.run {
                        if let index = drafts.firstIndex(where: { $0.id == draftID }) {
                            drafts[index].photoData = jpeg
                        }
                    }
                }
            }
        }
    }

    // MARK: - Pieces

    private var header: some View {
        VStack(spacing: 10) {
            BannerView(text: "MONOPOLY BANKING")
            Text("ROLL, MOVE, SCAN")
                .font(.roundedBlack(18))
                .foregroundColor(.white)
                .shadow(color: Color.black.opacity(0.3), radius: 3, y: 2)
            Text("Tap a circle to add a photo. Scan each player's card once to link it.")
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
                .shadow(color: Color.black.opacity(0.25), radius: 3, y: 2)
        }
        .padding(.top, 8)
    }

    private var startingMoneyCard: some View {
        HStack(spacing: 10) {
            Image(systemName: "banknote.fill")
                .font(.system(size: 22, weight: .bold))
                .foregroundColor(Theme.bgGreenDark)
            Text("Starting money")
                .font(.system(size: 17, weight: .heavy, design: .rounded))
                .foregroundColor(Theme.ink)
            Spacer()
            Text("M")
                .font(.roundedBlack(20))
                .foregroundColor(Theme.bgGreenDark)
            TextField("1500", text: $startingBalanceText)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .font(.roundedBlack(20))
                .foregroundColor(Theme.ink)
                .frame(width: 90)
                .padding(8)
                .background(Color(red: 0.94, green: 0.96, blue: 0.94))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .padding(16)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: Color.black.opacity(0.20), radius: 6, y: 3)
    }

    private func playerCard(draft: Binding<DraftPlayer>) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Button {
                    photoDraftID = draft.wrappedValue.id
                    pickingPhoto = true
                } label: {
                    PlayerAvatar(photoData: draft.wrappedValue.photoData,
                                 token: draft.wrappedValue.token,
                                 color: draft.wrappedValue.color,
                                 size: 76,
                                 ringWidth: 5)
                        .overlay(alignment: .bottomTrailing) {
                            CircleIconLabel(systemName: "camera.fill", size: 30)
                                .offset(x: 2, y: 2)
                        }
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 10) {
                    TextField("Player name", text: draft.name)
                        .font(.system(size: 19, weight: .heavy, design: .rounded))
                        .foregroundColor(Theme.ink)
                        .padding(10)
                        .background(Color(red: 0.94, green: 0.96, blue: 0.94))
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                    HStack(spacing: 8) {
                        ForEach(PlayerColor.allCases) { color in
                            Button {
                                draft.wrappedValue.color = color
                            } label: {
                                Circle()
                                    .fill(color.color)
                                    .frame(width: 30, height: 30)
                                    .overlay(
                                        Circle().stroke(
                                            draft.wrappedValue.color == color ? Theme.ink : Color.clear,
                                            lineWidth: 3
                                        )
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if drafts.count > 2 {
                    Button {
                        drafts.removeAll { $0.id == draft.wrappedValue.id }
                    } label: {
                        Image(systemName: "minus.circle.fill")
                            .font(.title2)
                            .foregroundColor(.red)
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 10) {
                Menu {
                    ForEach(tokenChoices(for: draft.wrappedValue.token),
                            id: \.self) { token in
                        Button(token) { draft.wrappedValue.token = token }
                    }
                } label: {
                    Text(draft.wrappedValue.token)
                        .font(.system(size: 26))
                        .frame(width: 52, height: 48)
                        .background(draft.wrappedValue.color.color.opacity(0.18))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                Image(systemName: "creditcard.fill")
                    .foregroundColor(draft.wrappedValue.color.color)
                TextField("Card code", text: draft.cardCode)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.characters)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundColor(Theme.ink)
                    .padding(10)
                    .background(Color(red: 0.94, green: 0.96, blue: 0.94))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                Button {
                    scanningDraftID = draft.wrappedValue.id
                } label: {
                    Label("Scan", systemImage: "barcode.viewfinder")
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .background(
                            LinearGradient(
                                colors: [Theme.buttonBlueLight, Theme.buttonBlueDark],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            if draft.wrappedValue.cardCode.hasPrefix(MarkerCode.prefix) {
                Label("Card linked", systemImage: "checkmark.circle.fill")
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                    .foregroundColor(Theme.bgGreenDark)
            }
        }
        .padding(16)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(draft.wrappedValue.color.color, lineWidth: 3)
        )
        .shadow(color: Color.black.opacity(0.20), radius: 6, y: 3)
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
                DraftPlayer(name: $0.name, color: $0.color, token: $0.token,
                            cardCode: $0.cardCode, photoData: $0.photoData)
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
                    : draft.cardCode.trimmingCharacters(in: .whitespaces),
                photoData: draft.photoData
            )
        }
        store.startGame(players: players, startingBalance: starting)
    }
}
